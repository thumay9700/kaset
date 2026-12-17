import AppKit
import Testing
@testable import Kaset

@Suite(.tags(.service))
@MainActor
struct NotchPlayerHostingTests {
    @Test func expandedPanelLaysOutItsPlaybackControls() {
        _ = NSApplication.shared
        let placement = NotchPlacement(
            notchRect: CGRect(x: 620, y: 878, width: 200, height: 22),
            isPhysicalNotch: false,
            screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        )
        let model = NotchPlayerViewModel(placement: placement, showsLiveActivity: false)
        model.isExpanded = true
        let host = NotchPlayerWindowController.makeHostingView(
            model: model, player: PlayerService(), auth: AuthService(webKitManager: MockWebKitManager())
        )
        let window = NSWindow(contentRect: NotchGeometry.expandedRect(for: placement), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        #expect(host.window === window)
        #expect(host.bounds.height > 0)
    }
}
