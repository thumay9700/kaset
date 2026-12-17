import Testing
@testable import Kaset

struct NotchSongLayoutTests {
    @Test func syntheticFitsTitlesBetweenInitialAndMaximumWidth() {
        let short = NotchSongLayout(notchWidth: 200, physical: false, textWidth: 100, availableWidth: 3008)
        let medium = NotchSongLayout(notchWidth: 200, physical: false, textWidth: 230, availableWidth: 3008)
        let long = NotchSongLayout(notchWidth: 200, physical: false, textWidth: 800, availableWidth: 3008)
        #expect(short.width == 256 && short.textWidth == 100)
        #expect(medium.width == 304 && medium.textWidth == 230)
        #expect(long.width == 420 && long.textWidth == 346)
    }

    @Test func physicalAddsEqualWingsAndLimitsTextTo160Points() {
        let short = NotchSongLayout(notchWidth: 180, physical: true, textWidth: 60, availableWidth: 1512)
        let long = NotchSongLayout(notchWidth: 180, physical: true, textWidth: 900, availableWidth: 1512)
        #expect(short.width == 380 && short.textWidth == 60)
        #expect(long.width == 580 && long.textWidth == 160)
    }

    @Test func narrowScreenClampsBothLayouts() {
        let synthetic = NotchSongLayout(notchWidth: 200, physical: false, textWidth: 750, availableWidth: 300)
        let physical = NotchSongLayout(notchWidth: 180, physical: true, textWidth: 750, availableWidth: 340)
        #expect(synthetic.width == 300 && synthetic.textWidth == 226)
        #expect(physical.width == 340 && physical.textWidth == 40)
    }

    @Test func hiddenTextKeepsExistingLiveWidth() {
        let layout = NotchSongLayout(notchWidth: 200, physical: false, textWidth: nil, availableWidth: 3008)
        #expect(layout.width == 256 && layout.textWidth == 0)
    }

    @Test func onlyOverflowingEnabledMarqueeScrolls() {
        #expect(NotchMarqueePlan(textWidth: 122, slotWidth: 122, enabled: true) == nil)
        #expect(NotchMarqueePlan(textWidth: 122, slotWidth: 100, enabled: false) == nil)
        #expect(NotchMarqueePlan(textWidth: 122, slotWidth: 0, enabled: true) == nil)
    }

    @Test func marqueeHoldsThenMovesLinearlyAndLoops() throws {
        let plan = try #require(NotchMarqueePlan(textWidth: 118, slotWidth: 80, enabled: true))
        #expect(plan.distance == 150)
        #expect(plan.scrollDuration == 5)
        #expect(plan.offset(at: 1.5) == 0)
        #expect(abs(plan.offset(at: 2.6) + 30) < 0.001)
        #expect(plan.offset(at: 6.6) == 0)
    }
}
