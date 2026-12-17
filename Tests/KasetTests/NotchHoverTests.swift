import CoreGraphics
import Testing
@testable import Kaset

struct NotchHoverTests {
    private let collapsed = CGRect(x: 1404, y: 1661, width: 200, height: 31)
    private let expanded = CGRect(x: 1306, y: 1503, width: 396, height: 189)
    private let edge = CGPoint(x: 1504, y: 1692)
    private let outside = CGPoint(x: 2400, y: 1092)

    @Test func enteringAtTopEdgeDebouncesAndDoesNotNeedMoreMovement() {
        var hover = NotchHover()
        self.update(&hover, self.edge, 0)
        self.update(&hover, self.edge, 59)
        #expect(!hover.isExpanded)
        self.update(&hover, self.edge, 60)
        #expect(hover.isExpanded)
    }

    @Test func brieflyCrossingThePillDoesNotExpand() {
        var hover = NotchHover()
        self.update(&hover, self.edge, 0)
        self.update(&hover, self.outside, 59)
        self.update(&hover, self.outside, 200)
        #expect(!hover.isExpanded)
    }

    @Test func collapseWaitsFor250MillisecondsOutside() {
        var hover = self.openHover()
        self.update(&hover, self.outside, 100)
        self.update(&hover, self.outside, 349)
        #expect(hover.isExpanded)
        self.update(&hover, self.outside, 350)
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
        self.update(&hover, self.edge, 300)
        self.update(&hover, self.outside, 301)
        self.update(&hover, self.outside, 550)
        #expect(hover.isExpanded)
        self.update(&hover, self.outside, 551)
        #expect(!hover.isExpanded)
    }

    @Test func collapsingSurfaceShrinksWhileContentsFade() {
        let placement = NotchPlacement(
            notchRect: self.collapsed, isPhysicalNotch: false, screenFrame: CGRect(x: 0, y: 0, width: 3008, height: 1692)
        )
        let open = NotchSurface(placement: placement, expanded: true, live: false)
        let closed = NotchSurface(placement: placement, expanded: false, live: false)
        let motion = NotchMotion(start: .zero, from: open, to: closed, fromOpacity: 1, isOpening: false)
        let middle = motion.presentation(at: .milliseconds(60))
        #expect(middle.surface.rect.width < open.rect.width && middle.surface.rect.width > closed.rect.width)
        #expect(middle.surface.rect.height < open.rect.height && middle.surface.rect.height > closed.rect.height)
        #expect(middle.surface.bottomRadius < open.bottomRadius && middle.surface.topRadius > closed.topRadius)
        #expect(middle.opacity > 0 && middle.opacity < 1)
        #expect(motion.presentation(at: .milliseconds(120)).opacity == 0)
        #expect(motion.presentation(at: NotchMotion.duration).surface == closed)
    }

    @Test func transparentCornersAndPanelMarginAreNotClickable() {
        let placement = NotchPlacement(
            notchRect: self.collapsed, isPhysicalNotch: false, screenFrame: CGRect(x: 0, y: 0, width: 3008, height: 1692)
        )
        let surface = NotchSurface(placement: placement, expanded: true, live: false)
        let panel = NotchGeometry.panelRect(for: placement)
        #expect(panel.size == CGSize(width: 420, height: 201))
        #expect(surface.contains(self.edge))
        #expect(!surface.contains(CGPoint(x: surface.rect.minX + 1, y: surface.rect.minY + 1)))
        #expect(!surface.contains(CGPoint(x: panel.midX, y: panel.minY + 1)))
    }

    private func openHover() -> NotchHover {
        var hover = NotchHover()
        self.update(&hover, self.edge, 0)
        self.update(&hover, self.edge, 60)
        return hover
    }

    private func update(_ hover: inout NotchHover, _ cursor: CGPoint, _ milliseconds: Int, dragging: Bool = false) {
        hover.update(cursor: cursor, now: .milliseconds(milliseconds), collapsed: self.collapsed, expanded: self.expanded, dragging: dragging)
    }
}
