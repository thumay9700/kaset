import CoreGraphics
import Foundation

struct NotchSongLayout {
    static let artSize: CGFloat = 24
    static let expandedArtSize: CGFloat = 96
    static let barsWidth: CGFloat = 14
    static let syntheticPadding: CGFloat = 12
    static let physicalOuterPadding: CGFloat = 16
    static let physicalInnerPadding: CGFloat = 4
    static let physicalGap: CGFloat = 6
    static let spacing: CGFloat = 6
    static let maxSyntheticWidth: CGFloat = 420
    static let maxPhysicalText: CGFloat = 160

    let width: CGFloat
    let textWidth: CGFloat

    init(notchWidth: CGFloat, physical: Bool, textWidth: CGFloat?, availableWidth: CGFloat) {
        let baseline = notchWidth + 2 * NotchGeometry.liveWing
        guard let textWidth else {
            self.width = min(availableWidth, baseline)
            self.textWidth = 0
            return
        }
        if physical {
            let decorations = Self.physicalOuterPadding + Self.physicalInnerPadding + Self.physicalGap + Self.barsWidth
            let wingBudget = max(0, (availableWidth - notchWidth) / 2)
            let text = max(0, min(ceil(textWidth), Self.maxPhysicalText, wingBudget - decorations))
            let artWing = Self.physicalOuterPadding + Self.artSize
            let wing = max(artWing, decorations + text)
            self.width = min(availableWidth, max(baseline, notchWidth + 2 * wing))
            self.textWidth = text
        } else {
            let decorations = 2 * Self.syntheticPadding + Self.artSize + Self.barsWidth + 2 * Self.spacing
            let limit = min(availableWidth, Self.maxSyntheticWidth)
            let text = max(0, min(ceil(textWidth), limit - decorations))
            self.width = min(limit, max(baseline, decorations + text))
            self.textWidth = text
        }
    }
}

struct NotchMarqueePlan: Hashable {
    static let hold = 1.6
    static let speed: CGFloat = 30
    static let gap: CGFloat = 32
    static let edgeFade: CGFloat = 12
    static let crossfade = 0.2

    let distance: CGFloat
    let scrollDuration: TimeInterval

    init?(textWidth: CGFloat, slotWidth: CGFloat, enabled: Bool) {
        guard enabled, slotWidth > 0, textWidth > slotWidth else { return nil }
        self.distance = textWidth + Self.gap
        self.scrollDuration = self.distance / Self.speed
    }

    func offset(at elapsed: TimeInterval) -> CGFloat {
        let period = Self.hold + self.scrollDuration
        let phase = max(0, elapsed).truncatingRemainder(dividingBy: period)
        return -max(0, phase - Self.hold) * Self.speed
    }
}
