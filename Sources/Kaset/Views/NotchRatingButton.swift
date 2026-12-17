import SwiftUI

struct NotchRatingButton: View {
    let control: PlayerControl
    let identifier: String
    let isGuest: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tap = 0

    var body: some View {
        let help = self.isGuest ? String(localized: "Sign in to rate songs") : self.control.label
        Button {
            self.control.action()
            if !self.reduceMotion {
                self.tap += 1
            }
        } label: {
            Image(systemName: self.control.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PlayerControlStyle.flat.foreground(isActive: self.control.isActive))
                .keyframeAnimator(initialValue: 1.0, trigger: self.tap) { content, scale in
                    content.scaleEffect(scale)
                } keyframes: { _ in
                    SpringKeyframe(1.18, duration: 0.10, spring: .bouncy)
                    SpringKeyframe(1.0, duration: 0.16, spring: .snappy)
                }
                .frame(width: 24, height: 24)
                .contentShape(.rect)
                .opacity(self.isGuest ? 0.4 : 1)
        }
        .buttonStyle(.plain)
        .disabled(self.isGuest || !self.control.isEnabled)
        .help(help)
        .accessibilityLabel(self.control.label)
        .accessibilityValue(self.control.value ?? "")
        .accessibilityHint(self.isGuest ? help : "")
        .accessibilityIdentifier(self.identifier)
    }
}
