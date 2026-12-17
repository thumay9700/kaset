import CoreGraphics
import Testing
@testable import Kaset

struct NotchHoverTests {
    private let collapsed = CGRect(x: 1404, y: 1661, width: 200, height: 31)
    private let expanded = CGRect(x: 1304, y: 1535, width: 400, height: 157)
    private let edge = CGPoint(x: 1504, y: 1692)
    private let outside = CGPoint(x: 2400, y: 1092)

    @Test func enteringAtTopEdgeDebouncesAndDoesNotNeedMoreMovement() {
        var hover = NotchHover()
        self.update(&hover, self.edge, 0)
        self.update(&hover, self.edge, 29)
        #expect(!hover.isExpanded)
        self.update(&hover, self.edge, 30)
        #expect(hover.isExpanded)
    }

    @Test func brieflyCrossingThePillDoesNotExpand() {
        var hover = NotchHover()
        self.update(&hover, self.edge, 0)
        self.update(&hover, self.outside, 29)
        self.update(&hover, self.outside, 200)
        #expect(!hover.isExpanded)
    }

    @Test func collapseWaitsFor180MillisecondsOutside() {
        var hover = self.openHover()
        self.update(&hover, self.outside, 100)
        self.update(&hover, self.outside, 279)
        #expect(hover.isExpanded)
        self.update(&hover, self.outside, 280)
        #expect(!hover.isExpanded)
    }

    @Test func dragHoldsOpenUntilMouseUpOutside() {
        var hover = self.openHover()
        self.update(&hover, self.outside, 100, dragging: true)
        self.update(&hover, self.outside, 600, dragging: true)
        #expect(hover.isExpanded)
        self.update(&hover, self.outside, 601)
        #expect(!hover.isExpanded)
    }

    @Test func reentryCancelsThePreviousCollapse() {
        var hover = self.openHover()
        self.update(&hover, self.outside, 100)
        self.update(&hover, self.edge, 220)
        self.update(&hover, self.outside, 221)
        self.update(&hover, self.outside, 400)
        #expect(hover.isExpanded)
        self.update(&hover, self.outside, 401)
        #expect(!hover.isExpanded)
    }

    @Test func targetsShareTopCenterAndChangeSizeAndRadii() {
        let closed = NotchSurface(placement: self.placement, expanded: false, live: false)
        let open = NotchSurface(placement: self.placement, expanded: true, live: false)
        #expect(closed.rect == self.collapsed)
        #expect(open.rect == self.expanded)
        #expect(closed.rect.maxY == open.rect.maxY)
        #expect(closed.rect.midX == open.rect.midX)
        #expect(closed.topRadius == 6 && closed.bottomRadius == 9)
        #expect(open.topRadius == 16 && open.bottomRadius == 24)
    }

    @Test func transitionHitAreaUsesBothEndpoints() {
        let closed = NotchSurface(placement: self.placement, expanded: false, live: false)
        let open = NotchSurface(placement: self.placement, expanded: true, live: false)
        let lowerControl = CGPoint(x: 1504, y: 1560)
        #expect(!closed.contains(lowerControl))
        #expect(open.contains(lowerControl, transitioningFrom: closed))
        #expect(closed.contains(lowerControl, transitioningFrom: open))
        #expect(!closed.contains(self.outside, transitioningFrom: open))
    }

    @Test func openingAndClosingHaveDistinctAnimationTimings() {
        #expect(NotchAnimation.openResponse == 0.30 && NotchAnimation.openDamping == 0.78)
        #expect(NotchAnimation.closeResponse == 0.26 && NotchAnimation.closeDamping == 0.92)
        #expect(NotchAnimation.contentOpenDelay == 0.04 && NotchAnimation.contentOpenDuration == 0.16)
        #expect(NotchAnimation.contentCloseDuration == 0.10)
        #expect(NotchAnimation.contentOpenScale == 0.96 && NotchAnimation.contentOpenBlur == 4)
        #expect(NotchAnimation.contentCloseScale == 0.97)
    }

    @Test func transparentCornersAndPanelMarginAreNotClickable() {
        let surface = NotchSurface(placement: self.placement, expanded: true, live: false)
        let panel = NotchGeometry.panelRect(for: self.placement)
        #expect(panel.size == CGSize(width: 444, height: 169))
        #expect(surface.contains(self.edge))
        #expect(!surface.contains(CGPoint(x: surface.rect.minX + 1, y: surface.rect.minY + 1)))
        #expect(!surface.contains(CGPoint(x: panel.midX, y: panel.minY + 1)))
    }

    private var placement: NotchPlacement {
        NotchPlacement(notchRect: self.collapsed, isPhysicalNotch: false, screenFrame: CGRect(x: 0, y: 0, width: 3008, height: 1692))
    }

    private func openHover() -> NotchHover {
        var hover = NotchHover()
        self.update(&hover, self.edge, 0)
        self.update(&hover, self.edge, 30)
        return hover
    }

    private func update(_ hover: inout NotchHover, _ cursor: CGPoint, _ milliseconds: Int, dragging: Bool = false) {
        hover.update(cursor: cursor, now: .milliseconds(milliseconds), collapsed: self.collapsed, expanded: self.expanded, dragging: dragging)
    }
}
