import AppKit
import SwiftUI

@MainActor
private final class NotchPanel: NSPanel {
    var isSeeking = false {
        didSet {
            guard oldValue != self.isSeeking else { return }
            if self.isSeeking {
                self.makeKey()
            } else if self.isKeyWindow {
                self.resignKey()
            }
        }
    }

    override var canBecomeKey: Bool {
        self.isSeeking
    }

    override var canBecomeMain: Bool {
        false
    }
}

@MainActor
@Observable
final class NotchPlayerViewModel {
    var placement: NotchPlacement
    var showsLiveActivity: Bool
    var isExpanded = false

    init(placement: NotchPlacement, showsLiveActivity: Bool) {
        self.placement = placement
        self.showsLiveActivity = showsLiveActivity
    }
}

@MainActor
final class NotchPlayerWindowController {
    struct Configuration: Equatable {
        let isEnabled: Bool
        let allowsSynthetic: Bool
        let showsLiveActivity: Bool
    }

    static let shared = NotchPlayerWindowController()

    private var configuration = Configuration(isEnabled: false, allowsSynthetic: false, showsLiveActivity: false)
    private var player: PlayerService?
    private var auth: AuthService?
    private var panel: NotchPanel?
    private var model: NotchPlayerViewModel?
    private var collapseTask: Task<Void, Never>?
    private var mouseUpMonitor: Any?
    private var screenTask: Task<Void, Never>?
    private var spaceTask: Task<Void, Never>?

    func sync(configuration: Configuration, playerService: PlayerService, authService: AuthService) {
        guard configuration.isEnabled else {
            self.close()
            return
        }
        self.configuration = configuration
        self.player = playerService
        self.auth = authService
        self.observeGeometryChanges()
        self.updateGeometry()
    }

    func close() {
        self.screenTask?.cancel()
        self.screenTask = nil
        self.spaceTask?.cancel()
        self.spaceTask = nil
        self.removePanel()
        self.player = nil
        self.auth = nil
    }

    private func observeGeometryChanges() {
        guard self.screenTask == nil else { return }
        self.screenTask = self.observe(NotificationCenter.default, name: NSApplication.didChangeScreenParametersNotification)
        self.spaceTask = self.observe(NSWorkspace.shared.notificationCenter, name: NSWorkspace.activeSpaceDidChangeNotification)
    }

    private func observe(_ center: NotificationCenter, name: Notification.Name) -> Task<Void, Never> {
        let notifications = center.notifications(named: name).map { _ in () }
        return Task { @MainActor [weak self] in
            for await _ in notifications {
                guard !Task.isCancelled else { return }
                self?.updateGeometry()
            }
        }
    }

    private func updateGeometry() {
        let placements = NSScreen.screens.compactMap {
            NotchGeometry.placement(for: $0, allowSynthetic: self.configuration.allowsSynthetic)
        }
        guard let placement = NotchGeometry.targetPlacement(placements: placements, mainScreenFrame: NSScreen.main?.frame),
              let player = self.player, let auth = self.auth
        else {
            self.removePanel()
            return
        }
        guard let model = self.model, let panel = self.panel else {
            self.show(at: placement, player: player, auth: auth)
            return
        }
        if model.placement != placement {
            self.stopTrackingCollapse()
            model.isExpanded = false
            model.placement = placement
        }
        model.showsLiveActivity = self.configuration.showsLiveActivity
        self.resize(panel, using: model)
    }

    private func show(at placement: NotchPlacement, player: PlayerService, auth: AuthService) {
        let model = NotchPlayerViewModel(placement: placement, showsLiveActivity: self.configuration.showsLiveActivity)
        let frame = NotchGeometry.collapsedRect(for: placement)
        let panel = NotchPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.identifier = NSUserInterfaceItemIdentifier(AccessibilityID.NotchPlayer.container)
        let hostingView = Self.makeHostingView(model: model, player: player, auth: auth) { [weak panel] isSeeking in
            panel?.isSeeking = isSeeking
        }
        hostingView.hoverChanged = { [weak self] in self?.hoverChanged($0) }
        panel.contentView = hostingView
        self.model = model
        self.panel = panel
        panel.orderFrontRegardless()
    }

    static func makeHostingView(
        model: NotchPlayerViewModel, player: PlayerService, auth: AuthService, onSeekEditingChanged: ((Bool) -> Void)? = nil
    ) -> NotchHostingView {
        let content = NotchPlayerView(model: model, player: player, auth: auth, onSeekEditingChanged: onSeekEditingChanged)
            .environment(player)
            .environment(WebKitManager.shared)
            .environment(auth)
            .environment(FavoritesManager.shared)
            .environment(SongLikeStatusManager.shared)
        let hostingView = NotchHostingView(rootView: AnyView(content))
        hostingView.sizingOptions = []
        hostingView.safeAreaRegions = []
        return hostingView
    }

    private func hoverChanged(_ hovering: Bool) {
        self.collapseTask?.cancel()
        self.collapseTask = nil
        guard let panel = self.panel, let model = self.model else { return }
        if hovering, !model.isExpanded {
            HapticService.toggle()
            model.isExpanded = true
            self.monitorMouseUp()
            self.resize(panel, using: model)
        } else if !hovering, model.isExpanded {
            self.scheduleCollapse()
        }
    }

    private func monitorMouseUp() {
        self.mouseUpMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp, .rightMouseUp, .otherMouseUp]) { [weak self] event in
            Task { @MainActor [weak self] in self?.checkAfterMouseUp() }
            return event
        }
    }

    private func checkAfterMouseUp() {
        guard self.model?.isExpanded == true, let panel = self.panel, !panel.frame.contains(NSEvent.mouseLocation) else { return }
        self.scheduleCollapse()
    }

    private func scheduleCollapse() {
        self.collapseTask?.cancel()
        self.collapseTask = Task { @MainActor [weak self] in
            repeat {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
            } while self?.isHandlingDrag == true
            self?.collapseIfOutside()
        }
    }

    private var isHandlingDrag: Bool {
        self.panel?.isSeeking == true || NSEvent.pressedMouseButtons != 0
    }

    private func collapseIfOutside() {
        self.collapseTask = nil
        guard let panel = self.panel, let model = self.model, !panel.frame.contains(NSEvent.mouseLocation) else { return }
        self.stopTrackingCollapse()
        model.isExpanded = false
        self.resize(panel, using: model)
    }

    private func stopTrackingCollapse() {
        self.collapseTask?.cancel()
        self.collapseTask = nil
        if let mouseUpMonitor = self.mouseUpMonitor {
            NSEvent.removeMonitor(mouseUpMonitor)
            self.mouseUpMonitor = nil
        }
    }

    private func resize(_ panel: NotchPanel, using model: NotchPlayerViewModel) {
        let frame = model.isExpanded
            ? NotchGeometry.expandedRect(for: model.placement)
            : NotchGeometry.collapsedRect(for: model.placement)
        guard panel.frame != frame else { return }
        panel.setFrame(frame, display: true)
        if model.isExpanded, !frame.contains(NSEvent.mouseLocation) {
            self.scheduleCollapse()
        }
    }

    private func removePanel() {
        self.stopTrackingCollapse()
        let panel = self.panel
        self.panel = nil
        self.model = nil
        panel?.isSeeking = false
        panel?.contentView = nil
        panel?.close()
    }
}

@MainActor
final class NotchHostingView: NSHostingView<AnyView> {
    var hoverChanged: ((Bool) -> Void)?
    private var hoverArea: NSTrackingArea?

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard self.hoverArea == nil else { return }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.inVisibleRect, .mouseEnteredAndExited, .activeAlways, .enabledDuringMouseDrag],
            owner: self,
            userInfo: nil
        )
        self.addTrackingArea(area)
        self.hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        if event.trackingArea === self.hoverArea {
            self.hoverChanged?(true)
        } else {
            super.mouseEntered(with: event)
        }
    }

    override func mouseExited(with event: NSEvent) {
        if event.trackingArea === self.hoverArea {
            self.hoverChanged?(false)
        } else {
            super.mouseExited(with: event)
        }
    }
}
