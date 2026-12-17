import CoreGraphics
import Testing
@testable import Kaset

struct NotchGeometryTests {
    private let laptop = CGRect(x: -3024, y: 120, width: 1512, height: 982)
    private let external = CGRect(x: 0, y: 0, width: 1920, height: 1080)

    @Test func physicalNotchUsesAuxiliaryEdgesAndScreenOrigin() throws {
        let placement = try #require(self.physicalPlacement())
        #expect(placement.isPhysicalNotch)
        #expect(placement.notchRect == CGRect(x: -2370, y: 1065, width: 206, height: 37))
    }

    @Test func mirroredScreenRequiresSyntheticFallback() throws {
        #expect(self.syntheticPlacement(allowed: false) == nil)
        let placement = try #require(self.syntheticPlacement())
        #expect(!placement.isPhysicalNotch)
        #expect(placement.notchRect == CGRect(x: 860, y: 1056, width: 200, height: 24))
    }

    @Test func missingAuxiliaryAreasNeverCountAsPhysicalNotch() {
        #expect(NotchGeometry.placement(
            screenFrame: self.external, safeAreaTop: 24, auxiliaryLeft: nil, auxiliaryRight: nil,
            allowSynthetic: false
        ) == nil)
    }

    @Test func targetPrefersPhysicalNotchOverMainScreen() throws {
        let physical = try #require(self.physicalPlacement())
        let external = try #require(self.syntheticPlacement())
        #expect(NotchGeometry.targetPlacement(placements: [external, physical], mainScreenFrame: self.external) == physical)
    }

    @Test func targetPrefersMainScreenForSyntheticFallback() throws {
        let main = try #require(self.syntheticPlacement())
        let secondary = NotchPlacement(notchRect: main.notchRect, isPhysicalNotch: false, screenFrame: self.laptop)
        #expect(NotchGeometry.targetPlacement(placements: [secondary, main], mainScreenFrame: self.external) == main)
        #expect(NotchGeometry.targetPlacement(placements: [secondary, main], mainScreenFrame: nil) == secondary)
    }

    @Test func physicalFrameEqualsTheNotch() throws {
        let placement = try #require(self.physicalPlacement())
        let expanded = NotchGeometry.expandedRect(for: placement)
        #expect(NotchGeometry.collapsedRect(for: placement) == placement.notchRect)
        #expect(expanded.maxY == placement.notchRect.maxY)
        #expect(self.laptop.contains(expanded))
    }

    @Test func syntheticPanelExpandsDownFromTopEdge() throws {
        let placement = try #require(self.syntheticPlacement())
        #expect(NotchGeometry.collapsedRect(for: placement) == placement.notchRect)
        let expanded = NotchGeometry.expandedRect(for: placement)
        #expect(expanded.maxY == self.external.maxY)
        #expect(expanded.midX == self.external.midX)
        #expect(expanded.width > placement.notchRect.width)
    }

    @Test func expandedFrameClampsToScreenBounds() {
        let screen = CGRect(x: 100, y: 200, width: 300, height: 140)
        let placement = NotchPlacement(
            notchRect: CGRect(x: 300, y: 284, width: 90, height: 32), isPhysicalNotch: false, screenFrame: screen
        )
        #expect(NotchGeometry.expandedRect(for: placement) == CGRect(x: 100, y: 200, width: 300, height: 116))
    }

    private func physicalPlacement() -> NotchPlacement? {
        NotchGeometry.placement(
            screenFrame: self.laptop,
            safeAreaTop: 37,
            auxiliaryLeft: CGRect(x: -3024, y: 1065, width: 654, height: 37),
            auxiliaryRight: CGRect(x: -2164, y: 1065, width: 652, height: 37),
            allowSynthetic: false
        )
    }

    private func syntheticPlacement(allowed: Bool = true) -> NotchPlacement? {
        NotchGeometry.placement(
            screenFrame: self.external, safeAreaTop: 0, auxiliaryLeft: .zero, auxiliaryRight: .zero,
            allowSynthetic: allowed, menuBarHeight: 24
        )
    }
}
