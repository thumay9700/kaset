import AppKit

struct NotchPlacement: Equatable, Sendable {
    let notchRect: CGRect
    let isPhysicalNotch: Bool
    let screenFrame: CGRect
}

enum NotchGeometry {
    static let syntheticNotchSize = CGSize(width: 200, height: 32)
    static let collapsedWingWidth: CGFloat = 34
    static let expandedSize = CGSize(width: 396, height: 158)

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
        let top = screenFrame.maxY - max(0, menuBarHeight)
        guard allowSynthetic, top > screenFrame.minY else { return nil }
        let notch = Self.frame(size: Self.syntheticNotchSize, centerX: screenFrame.midX, top: top, in: screenFrame)
        return NotchPlacement(notchRect: notch, isPhysicalNotch: false, screenFrame: screenFrame)
    }

    static func targetPlacement(placements: [NotchPlacement], mainScreenFrame: CGRect?) -> NotchPlacement? {
        placements.first(where: \.isPhysicalNotch)
            ?? placements.first(where: { $0.screenFrame == mainScreenFrame })
            ?? placements.first
    }

    static func collapsedRect(for placement: NotchPlacement, showsLiveActivity: Bool) -> CGRect {
        let addedWidth = showsLiveActivity ? 2 * Self.collapsedWingWidth : 0
        let height = placement.isPhysicalNotch ? (showsLiveActivity ? 22.0 : 7.0) : placement.notchRect.height
        return Self.panelFrame(size: CGSize(width: placement.notchRect.width + addedWidth, height: height), for: placement)
    }

    static func expandedRect(for placement: NotchPlacement) -> CGRect {
        self.panelFrame(size: self.expandedSize, for: placement)
    }

    private static func panelFrame(size: CGSize, for placement: NotchPlacement) -> CGRect {
        let top = placement.isPhysicalNotch ? placement.notchRect.minY : placement.notchRect.maxY
        return Self.frame(size: size, centerX: placement.notchRect.midX, top: top, in: placement.screenFrame)
    }

    private static func frame(size: CGSize, centerX: CGFloat, top: CGFloat, in screen: CGRect) -> CGRect {
        let width = min(size.width, screen.width)
        let height = min(size.height, max(0, top - screen.minY))
        let left = min(max(centerX - width / 2, screen.minX), screen.maxX - width)
        return CGRect(x: left, y: top - height, width: width, height: height)
    }
}
