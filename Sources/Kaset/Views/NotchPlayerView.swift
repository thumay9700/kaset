import SwiftUI

struct NotchPlayerView: View {
    let model: NotchPlayerViewModel
    let player: PlayerService
    let auth: AuthService
    let onSeekEditingChanged: ((Bool) -> Void)?

    var body: some View {
        let presentation = self.model.presentation
        let frame = NotchGeometry.panelRect(for: self.model.placement)
        let surface = presentation.surface
        ZStack(alignment: .top) {
            surface.shape.fill(.black)
                .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
                .frame(width: surface.rect.width, height: surface.rect.height)
                .offset(x: surface.rect.midX - frame.midX)
                .accessibilityHidden(true)
            self.contents(surface: surface, opacity: presentation.opacity)
                .offset(x: surface.rect.midX - frame.midX)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }

    private func contents(surface: NotchSurface, opacity: Double) -> some View {
        let placement = self.model.placement
        let expanded = NotchGeometry.expandedRect(for: placement)
        return ZStack(alignment: .top) {
            self.collapsed(height: placement.notchRect.height)
                .opacity(1 - opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(self.model.isExpanded)
            if self.model.keepsControlsMounted {
                self.expanded
                    .frame(width: max(0, expanded.width - 32), height: max(0, expanded.height - placement.notchRect.height))
                    .scaleEffect(0.97 + 0.03 * opacity, anchor: .top)
                    .blur(radius: (1 - opacity) * 2)
                    .opacity(opacity)
                    .offset(y: placement.notchRect.height)
                    .allowsHitTesting(self.model.isExpanded && opacity > 0.9)
                    .accessibilityHidden(!self.model.isExpanded)
            }
        }
        .frame(width: surface.rect.width, height: surface.rect.height, alignment: .top)
        .clipShape(surface.shape)
    }

    private func collapsed(height: CGFloat) -> some View {
        Color.clear
            .overlay {
                if self.model.showsLiveActivity, let track = self.player.currentTrack {
                    HStack {
                        SongThumbnailView(song: track, size: min(18, max(1, height - 2)), cornerRadius: 4)
                        Spacer(minLength: 0)
                        NotchWaveformView()
                    }
                    .padding(.horizontal, 12)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityHidden(true)
                }
            }
            .frame(height: height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(self.collapsedLabel)
            .accessibilityIdentifier(AccessibilityID.NotchPlayer.collapsedPill)
    }

    private var collapsedLabel: String {
        let name = String(localized: "Notch Player")
        guard let title = self.player.currentTrack?.title else { return name }
        return "\(name), \(title)"
    }

    private var expanded: some View {
        VStack(spacing: 8) {
            self.nowPlaying
            SeekSlider(style: .nowPlaying, allowsWindowDragging: false, onEditingChanged: self.onSeekEditingChanged)
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.seekSlider)
            self.transport
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.playerControlStyle, .flat)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.NotchPlayer.expandedPanel)
    }

    private var nowPlaying: some View {
        HStack(spacing: 10) {
            self.artwork
            VStack(alignment: .leading, spacing: 2) {
                Text(self.player.currentTrack?.title ?? String(localized: "Not Playing"))
                    .font(.headline)
                    .accessibilityIdentifier(AccessibilityID.NotchPlayer.trackTitle)
                if let artist = self.player.currentTrack?.artistsDisplay, !artist.isEmpty {
                    Text(artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier(AccessibilityID.NotchPlayer.trackArtist)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if self.auth.hasPersonalAccount {
                PlayerControlButton(control: .dislike(self.player), size: 13, accessibilityID: AccessibilityID.NotchPlayer.dislikeButton)
                PlayerControlButton(control: .like(self.player), size: 13, accessibilityID: AccessibilityID.NotchPlayer.likeButton)
            }
        }
        .foregroundStyle(.white)
    }

    @ViewBuilder
    private var artwork: some View {
        if let track = self.player.currentTrack {
            SongThumbnailView(song: track, size: 48, cornerRadius: 8)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "music.note")
                .foregroundStyle(.secondary)
                .frame(width: 48, height: 48)
                .background(.white.opacity(0.12), in: .rect(cornerRadius: 8))
                .accessibilityHidden(true)
        }
    }

    private var transport: some View {
        HStack(spacing: 14) {
            PlayerControlButton(control: .shuffle(self.player, cyclesSmartShuffle: false), size: 13)
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.shuffleButton)
            PlayerControlButton(control: .previous(self.player))
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.previousButton)
            PlayerControlButton(control: .playPause(self.player), size: 20)
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.playPauseButton)
            PlayerControlButton(control: .next(self.player))
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.nextButton)
            PlayerControlButton(control: .repeatMode(self.player), size: 13)
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.repeatButton)
        }
        .disabled(self.player.hasNoLoadedMusicPlayback || self.player.isShowingAd)
    }
}
