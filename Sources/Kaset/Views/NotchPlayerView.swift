import SwiftUI

private struct NotchContentAppearance: ViewModifier {
    let opacity: Double
    let scale: CGFloat
    let blur: CGFloat

    func body(content: Content) -> some View {
        content.scaleEffect(self.scale, anchor: .top)
            .blur(radius: self.blur)
            .opacity(self.opacity)
    }
}

struct NotchPlayerView: View {
    private struct SongLineIdentity: Hashable {
        let trackID: String
        let text: NotchSongText
    }

    let model: NotchPlayerViewModel
    let player: PlayerService
    let auth: AuthService
    let onSeekEditingChanged: ((Bool) -> Void)?
    let onSongWidthChanged: ((CGFloat) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let surface = self.model.surface
        let frame = NotchGeometry.panelRect(for: self.model.placement)
        self.contents
            .frame(width: surface.rect.width, height: surface.rect.height, alignment: .top)
            .clipShape(surface.shape)
            .background {
                surface.shape.fill(.black)
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
                    .accessibilityHidden(true)
            }
            .offset(x: surface.rect.midX - frame.midX)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.colorScheme, .dark)
    }

    private var contents: some View {
        let placement = self.model.placement
        let isExpanded = self.model.isExpanded
        return ZStack(alignment: .top) {
            self.collapsed(height: placement.notchRect.height)
                .opacity(isExpanded ? 0 : 1)
                .animation(self.contentAnimation, value: isExpanded)
                .allowsHitTesting(false)
                .accessibilityHidden(isExpanded)
            if isExpanded || self.model.keepsClosingControls {
                self.animatedControls(for: placement)
            }
        }
    }

    private var contentAnimation: Animation? {
        guard !self.reduceMotion else { return nil }
        if self.model.isExpanded {
            return .easeOut(duration: NotchAnimation.contentOpenDuration).delay(NotchAnimation.contentOpenDelay)
        }
        return .easeIn(duration: NotchAnimation.contentCloseDuration)
    }

    private func animatedControls(for placement: NotchPlacement) -> some View {
        let isExpanded = self.model.isExpanded
        let frame = NotchGeometry.expandedRect(for: placement)
        let insertion = AnyTransition.modifier(
            active: NotchContentAppearance(opacity: 0, scale: NotchAnimation.contentOpenScale, blur: NotchAnimation.contentOpenBlur),
            identity: NotchContentAppearance(opacity: 1, scale: 1, blur: 0)
        )
        return self.expanded
            .frame(width: frame.width, height: max(0, frame.height - placement.notchRect.height))
            .modifier(NotchContentAppearance(opacity: isExpanded ? 1 : 0, scale: isExpanded ? 1 : NotchAnimation.contentCloseScale, blur: 0))
            .animation(self.contentAnimation, value: isExpanded)
            .offset(y: placement.notchRect.height)
            .allowsHitTesting(isExpanded)
            .accessibilityHidden(!isExpanded)
            .transition(.asymmetric(insertion: self.reduceMotion ? .identity : insertion.animation(self.contentAnimation), removal: .identity))
    }

    private func collapsed(height: CGFloat) -> some View {
        Color.clear
            .overlay {
                if let track = self.player.currentTrack {
                    if self.model.showsSong {
                        self.collapsedSong(track, height: height)
                    } else if self.model.showsLiveActivity {
                        HStack {
                            self.smallArtwork(track, height: height)
                            Spacer(minLength: 0)
                            NotchWaveformView()
                        }
                        .padding(.horizontal, self.model.placement.isPhysicalNotch ? 6 : NotchSongLayout.syntheticPadding)
                        .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
            .frame(height: height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(self.collapsedLabel)
            .accessibilityIdentifier(AccessibilityID.NotchPlayer.collapsedPill)
    }

    private func collapsedSong(_ track: Song, height: CGFloat) -> some View {
        let placement = self.model.placement
        let layout = NotchGeometry.songLayout(for: placement, textWidth: self.model.collapsedTextWidth)
        let song = NotchSongText(title: track.title, artist: track.artistsDisplay)
        let text = self.songLine(song, trackID: track.videoId, width: layout.textWidth)
        return Group {
            if placement.isPhysicalNotch {
                let wing = max(0, (layout.width - placement.notchRect.width) / 2)
                HStack(spacing: 0) {
                    self.smallArtwork(track, height: height)
                        .padding(.leading, NotchSongLayout.physicalOuterPadding)
                        .frame(width: wing, alignment: .leading)
                    Color.clear.frame(width: placement.notchRect.width)
                    HStack(spacing: NotchSongLayout.physicalGap) {
                        text
                        self.songWaveform
                    }
                    .padding(.leading, NotchSongLayout.physicalInnerPadding)
                    .padding(.trailing, NotchSongLayout.physicalOuterPadding)
                    .frame(width: wing, alignment: .trailing)
                }
            } else {
                HStack(spacing: NotchSongLayout.spacing) {
                    self.smallArtwork(track, height: height)
                    text
                    self.songWaveform
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func songLine(_ song: NotchSongText, trackID: String, width: CGFloat) -> some View {
        ZStack {
            NotchMarquee(text: song.text, scrolls: self.player.isPlaying && !self.model.isExpanded && !self.model.keepsClosingControls,
                         onMeasure: self.onSongWidthChanged)
                .id(SongLineIdentity(trackID: trackID, text: song))
                .transition(.opacity)
        }
        .frame(width: width)
        .animation(self.songCrossfade, value: SongLineIdentity(trackID: trackID, text: song))
    }

    private var songWaveform: some View {
        Color.clear.frame(width: NotchSongLayout.barsWidth, height: 13)
            .overlay {
                if self.model.showsLiveActivity, !self.model.isExpanded {
                    NotchWaveformView()
                }
            }
    }

    private func smallArtwork(_ track: Song, height: CGFloat) -> some View {
        NotchArtwork(song: track, size: min(NotchSongLayout.artSize, max(1, height - 2)), pixels: 96, cornerRadius: 6)
            .accessibilityHidden(true)
    }

    private var collapsedLabel: String {
        guard let track = self.player.currentTrack else { return String(localized: "Notch Player") }
        return NotchSongText(title: track.title, artist: track.artistsDisplay).label
    }

    private var songCrossfade: Animation? {
        self.reduceMotion ? nil : .easeInOut(duration: NotchMarqueePlan.crossfade)
    }

    private var expanded: some View {
        HStack(spacing: 12) {
            self.artwork
            VStack(alignment: .leading, spacing: 6) {
                self.nowPlaying
                SeekSlider(style: .notch, allowsWindowDragging: false, onEditingChanged: self.onSeekEditingChanged)
                    .accessibilityIdentifier(AccessibilityID.NotchPlayer.seekSlider)
                self.transport
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.playerControlStyle, .flat)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.NotchPlayer.expandedPanel)
    }

    private var nowPlaying: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                self.expandedTitle
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .layoutPriority(-1)
                NotchRatingButton(control: .like(self.player), identifier: AccessibilityID.NotchPlayer.likeButton, isGuest: !self.auth.hasPersonalAccount)
                NotchRatingButton(control: .dislike(self.player), identifier: AccessibilityID.NotchPlayer.dislikeButton, isGuest: !self.auth.hasPersonalAccount)
            }
            Text(self.byline)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.trackArtist)
        }
    }

    private var byline: String {
        guard let track = self.player.currentTrack else { return "" }
        return [track.artistsDisplay, track.album?.title ?? ""].filter { !$0.isEmpty }.joined(separator: " • ")
    }

    private var expandedTitle: some View {
        let title = self.player.currentTrack?.title ?? String(localized: "Not Playing")
        let identity = SongLineIdentity(trackID: self.player.currentTrack?.videoId ?? "", text: NotchSongText(title: title, artist: ""))
        return ZStack {
            NotchMarquee(text: Text(title).font(.system(size: 15, weight: .semibold)), scrolls: self.model.isExpanded && self.player.isPlaying)
                .id(identity)
                .transition(.opacity)
        }
        .animation(self.songCrossfade, value: identity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityIdentifier(AccessibilityID.NotchPlayer.trackTitle)
    }

    @ViewBuilder
    private var artwork: some View {
        if let track = self.player.currentTrack {
            NotchArtwork(song: track, size: NotchSongLayout.expandedArtSize, pixels: 300, cornerRadius: 14)
                .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "music.note")
                .foregroundStyle(.secondary)
                .frame(width: NotchSongLayout.expandedArtSize, height: NotchSongLayout.expandedArtSize)
                .background(.white.opacity(0.12), in: .rect(cornerRadius: 14))
                .accessibilityHidden(true)
        }
    }

    private var transport: some View {
        HStack(spacing: 0) {
            self.transportButton(.shuffle(self.player, cyclesSmartShuffle: false), size: 13, id: AccessibilityID.NotchPlayer.shuffleButton)
            self.transportButton(.previous(self.player), size: 16, id: AccessibilityID.NotchPlayer.previousButton)
            self.transportButton(.playPause(self.player), size: 30, id: AccessibilityID.NotchPlayer.playPauseButton)
            self.transportButton(.next(self.player), size: 16, id: AccessibilityID.NotchPlayer.nextButton)
            self.transportButton(.repeatMode(self.player), size: 13, id: AccessibilityID.NotchPlayer.repeatButton)
        }
        .disabled(self.player.hasNoLoadedMusicPlayback || self.player.isShowingAd)
    }

    private func transportButton(_ control: PlayerControl, size: CGFloat, id: String) -> some View {
        Button(action: control.action) {
            Image(systemName: control.symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(PlayerControlStyle.flat.foreground(isActive: control.isActive))
                .frame(maxWidth: .infinity, minHeight: 34)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!control.isEnabled)
        .help(control.label)
        .accessibilityLabel(control.label)
        .accessibilityValue(control.value ?? "")
        .accessibilityIdentifier(id)
    }
}
