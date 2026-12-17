import SwiftUI

struct PlaybackWindows: ViewModifier {
    let model: MainWindowModel
    let showMainWindow: () -> Void
    let hideMainWindow: () -> Void
    @State private var settings = SettingsManager.shared

    private var services: AppServices {
        self.model.services
    }

    private var player: PlayerService {
        self.services.player
    }

    private var youtube: YouTubePlayerService {
        self.services.youtubePlayer
    }

    func body(content: Content) -> some View {
        content
            .task { NowPlayingManager.shared.configureYouTubeRouting(youtubePlayerService: self.youtube, arbiter: self.services.arbiter) }
            .onChange(of: self.notchConfiguration, initial: true) { self.syncNotch($1) }
            .onChange(of: self.player.isPlaying) { _, isPlaying in
                guard isPlaying else { return }
                EqualizerService.shared.retryStartIfEnabled()
                self.services.arbiter.musicDidStartPlaying()
            }
            .onChange(of: self.youtube.surfaceLocation) { _, location in
                if location == .floating {
                    YouTubeVideoWindowController.shared.show(youtubePlayerService: self.youtube, authService: self.services.auth)
                } else {
                    YouTubeVideoWindowController.shared.close()
                }
            }
            .onChange(of: self.youtube.popInRequest) { _, request in
                guard request != nil else { return }
                guard self.settings.appExperience.includesVideo else { return self.youtube.consumePopInRequest() }
                self.settings.appSource = .video
                self.showMainWindow()
            }
            .onChange(of: self.player.showVideo) { _, showVideo in
                self.player.transport.syncVideoRecording()
                if showVideo {
                    VideoWindowController.shared.show(playerService: self.player, webKitManager: .shared, authService: self.services.auth)
                } else {
                    VideoWindowController.shared.close()
                }
            }
            .onChange(of: self.settings.appSource) { _, source in
                guard source == .video else { return }
                self.player.showLyrics = false
                self.player.showQueue = false
            }
            .onChange(of: self.settings.appExperience) { self.experienceChanged($1) }
            .onChange(of: self.player.isMiniPlayerVisible) { self.miniPlayerVisibilityChanged($1) }
            .onChange(of: self.player.miniPlayerPanel) { MiniPlayerWindowController.shared.syncWindowState() }
            .onChange(of: self.settings.keepMiniPlayerOnTop) { MiniPlayerWindowController.shared.syncWindowState() }
            .onChange(of: self.settings.keepYouTubeVideoOnTop) { YouTubeVideoWindowController.shared.syncWindowState() }
    }

    private func syncNotch(_ configuration: NotchPlayerWindowController.Configuration) {
        NotchPlayerWindowController.shared.sync(configuration: configuration, playerService: self.player, authService: self.services.auth)
    }

    private var notchConfiguration: NotchPlayerWindowController.Configuration {
        let musicFullScreen = self.settings.appSource == .music && self.player.showFullScreenPlayer
        let blocksNotch = musicFullScreen || self.player.showVideo || self.youtube.isWindowFullscreen
        let enabled = self.settings.notchPlayerEnabled && self.settings.appExperience.includesMusic && !blocksNotch
        let showsActivity = enabled && self.settings.notchPlayerLiveActivityEnabled
            && self.player.isPlaying && self.player.currentTrack != nil && !self.player.isShowingAd
        return .init(
            isEnabled: enabled,
            allowsSynthetic: self.settings.notchPlayerOnNonNotchScreens,
            showsLiveActivity: showsActivity,
            showsSong: enabled && self.settings.notchPlayerLiveActivityEnabled && self.settings.notchPlayerShowsSong
                && self.player.currentTrack != nil && !self.player.isShowingAd
        )
    }

    private func experienceChanged(_ experience: AppExperience) {
        if !experience.includesVideo {
            self.youtube.stop()
            YouTubeVideoWindowController.shared.close()
        }
        if experience.includesMusic {
            self.player.session.resumeAfterExperienceChange()
        } else {
            let restoresMainWindow = self.player.isMiniPlayerVisible && self.player.presentation.closeMiniPlayer()
            self.player.session.tearDownForExperienceChange()
            self.player.showFullScreenPlayer = false
            MiniPlayerWindowController.shared.close()
            if restoresMainWindow {
                _ = self.player.presentation.consumeMiniPlayerMainWindowRestoreRequest()
                self.showMainWindow()
            }
            VideoWindowController.shared.close()
            self.model.isCommandBarPresented = false
            AppIntentsBridge.shared.updateLibrary(.empty)
        }
        EqualizerService.shared.syncForAppExperience()
    }

    private func miniPlayerVisibilityChanged(_ isVisible: Bool) {
        guard isVisible else {
            MiniPlayerWindowController.shared.close()
            if self.player.presentation.consumeMiniPlayerMainWindowRestoreRequest() {
                self.showMainWindow()
            }
            return
        }
        MiniPlayerWindowController.shared.show(
            playerService: self.player,
            client: self.services.client,
            syncedLyricsService: self.services.syncedLyrics,
            authService: self.services.auth
        )
        guard self.player.miniPlayerMode == .switchFromMainWindow else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard self.player.isMiniPlayerVisible, self.player.miniPlayerMode == .switchFromMainWindow else { return }
            self.hideMainWindow()
        }
    }
}
