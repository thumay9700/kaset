import AppKit

struct NotchPlacement: Equatable, Sendable {
    let notchRect: CGRect
    let isPhysicalNotch: Bool
    let screenFrame: CGRect
}

enum NotchGeometry {
    static let syntheticNotchSize = CGSize(width: 200, height: 32)
    static let expandedSize = CGSize(width: 400, height: 126)
    static let shadowMargin: CGFloat = 12
    static let liveWing: CGFloat = 28

    static func placement(for screen: NSScreen, allowSynthetic: Bool) -> NotchPlacement? {
        let safeTop = screen.safeAreaInsets.top
        let tallestMenuBar = max(NSStatusBar.system.thickness, screen.frame.maxY - screen.visibleFrame.maxY)
        return Self.placement(
            screenFrame: screen.frame,
            safeAreaTop: safeTop,
            auxiliaryLeft: screen.auxiliaryTopLeftArea,
            auxiliaryRight: screen.auxiliaryTopRightArea,
            allowSynthetic: allowSynthetic,
            menuBarHeight: tallestMenuBar
        )
    }

    static func placement(
        screenFrame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryLeft: CGRect?,
        auxiliaryRight: CGRect?,
        allowSynthetic: Bool,
        menuBarHeight: CGFloat = 0
    ) -> NotchPlacement? {
        guard !screenFrame.isEmpty else { return nil }
        if safeAreaTop > 0, let left = auxiliaryLeft, let right = auxiliaryRight,
           !left.isEmpty, !right.isEmpty, left.maxX < right.minX
        {
            let notch = CGRect(x: left.maxX, y: screenFrame.maxY - safeAreaTop, width: right.minX - left.maxX, height: safeAreaTop)
            if screenFrame.contains(notch) {
                return NotchPlacement(notchRect: notch, isPhysicalNotch: true, screenFrame: screenFrame)
            }
        }
        guard allowSynthetic else { return nil }
        let height = min(Self.syntheticNotchSize.height, menuBarHeight > 0 ? menuBarHeight : Self.syntheticNotchSize.height)
        let size = CGSize(width: Self.syntheticNotchSize.width, height: height)
        let notch = Self.frame(size: size, centerX: screenFrame.midX, top: screenFrame.maxY, in: screenFrame)
        return NotchPlacement(notchRect: notch, isPhysicalNotch: false, screenFrame: screenFrame)
    }

    static func targetPlacement(placements: [NotchPlacement], mainScreenFrame: CGRect?) -> NotchPlacement? {
        placements.first(where: \.isPhysicalNotch)
            ?? placements.first(where: { $0.screenFrame == mainScreenFrame })
            ?? placements.first
    }

    static func songLayout(for placement: NotchPlacement, textWidth: CGFloat?) -> NotchSongLayout {
        NotchSongLayout(
            notchWidth: placement.notchRect.width, physical: placement.isPhysicalNotch,
            textWidth: textWidth, availableWidth: placement.screenFrame.width
        )
    }

    static func collapsedRect(for placement: NotchPlacement, live: Bool = false, textWidth: CGFloat? = nil) -> CGRect {
        guard live || textWidth != nil else { return placement.notchRect }
        let size = CGSize(width: Self.songLayout(for: placement, textWidth: textWidth).width, height: placement.notchRect.height)
        return Self.frame(size: size, centerX: placement.notchRect.midX, top: placement.notchRect.maxY, in: placement.screenFrame)
    }

    static func panelRect(for placement: NotchPlacement) -> CGRect {
        let widest = Self.collapsedRect(for: placement, live: true, textWidth: .greatestFiniteMagnitude)
        let surface = Self.expandedRect(for: placement).union(widest)
        let size = CGSize(width: surface.width + 2 * Self.shadowMargin, height: surface.height + Self.shadowMargin)
        return Self.frame(size: size, centerX: surface.midX, top: surface.maxY, in: placement.screenFrame)
    }

    static func expandedRect(for placement: NotchPlacement) -> CGRect {
        let size = CGSize(width: Self.expandedSize.width, height: Self.expandedSize.height + placement.notchRect.height)
        return Self.frame(size: size, centerX: placement.notchRect.midX, top: placement.notchRect.maxY, in: placement.screenFrame)
    }

    private static func frame(size: CGSize, centerX: CGFloat, top: CGFloat, in screen: CGRect) -> CGRect {
        let width = min(size.width, screen.width)
        let height = min(size.height, max(0, top - screen.minY))
        let left = min(max(centerX - width / 2, screen.minX), screen.maxX - width)
        return CGRect(x: left, y: top - height, width: width, height: height)
    }
}
