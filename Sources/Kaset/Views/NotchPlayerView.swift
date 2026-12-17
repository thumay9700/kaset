import SwiftUI

struct NotchPlayerView: View {
    let model: NotchPlayerViewModel
    let player: PlayerService
    let auth: AuthService
    let onSeekEditingChanged: ((Bool) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if self.model.isExpanded {
                VStack(spacing: 0) {
                    Color.black.frame(width: self.model.placement.notchRect.width, height: self.model.placement.notchRect.height)
                    self.expanded
                }
                .transition(.scale(scale: 0.72, anchor: .top).combined(with: .opacity))
            } else {
                self.collapsed
                    .transition(.identity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(self.reduceMotion ? nil : AppAnimation.spring, value: self.model.isExpanded)
        .environment(\.colorScheme, .dark)
    }

    private var collapsed: some View {
        let placement = self.model.placement
        let live = self.model.showsLiveActivity
        let size = NotchGeometry.collapsedRect(for: placement).size
        return UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: size.height / 2,
            bottomTrailingRadius: size.height / 2,
            topTrailingRadius: 0
        )
        .fill(.black)
        .overlay {
            if live, let track = self.player.currentTrack {
                HStack {
                    SongThumbnailView(song: track, size: min(18, size.height - 2), cornerRadius: 4)
                    Spacer(minLength: 0)
                    NotchWaveformView()
                }
                .padding(.horizontal, 10)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)
            }
        }
        .frame(width: size.width, height: size.height)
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
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22)
        return VStack(spacing: 8) {
            self.nowPlaying
            SeekSlider(style: .nowPlaying, allowsWindowDragging: false, onEditingChanged: self.onSeekEditingChanged)
                .accessibilityIdentifier(AccessibilityID.NotchPlayer.seekSlider)
            self.transport
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.94), in: shape)
        .compatGlass(interactive: true, in: shape)
        .clipShape(shape)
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
