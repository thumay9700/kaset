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
    var motion: NotchMotion?
    var now: Duration = .zero
    var reduceMotion = false

    var keepsControlsMounted: Bool {
        self.isExpanded || self.motion != nil
    }

    var presentation: (surface: NotchSurface, opacity: Double) {
        self.motion?.presentation(at: self.now) ?? (self.target, self.isExpanded ? 1 : 0)
    }

    private var target: NotchSurface {
        NotchSurface(placement: self.placement, expanded: self.isExpanded, live: self.showsLiveActivity)
    }

    func transition(expanded: Bool, live: Bool) {
        guard expanded != self.isExpanded || live != self.showsLiveActivity else { return }
        if expanded, self.isExpanded {
            self.showsLiveActivity = live
            return
        }
        let current = self.presentation
        self.isExpanded = expanded
        self.showsLiveActivity = live
        guard !self.reduceMotion else {
            self.motion = nil
            return
        }
        self.motion = NotchMotion(
            start: self.now, from: current.surface, to: self.target, fromOpacity: current.opacity, isOpening: expanded
        )
    }

    func advance(to now: Duration) {
        self.now = now
        if let motion, now - motion.start >= NotchMotion.duration {
            self.motion = nil
        }
    }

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
    private let epoch = ContinuousClock.now
    private var hover = NotchHover()
    private var pointerTask: Task<Void, Never>?
    private var globalPointerMonitor: Any?
    private var localPointerMonitor: Any?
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
            self.hover = NotchHover()
            model.motion = nil
            model.isExpanded = false
            model.placement = placement
            let frame = NotchGeometry.panelRect(for: placement)
            if panel.frame != frame {
                panel.setFrame(frame, display: true)
            }
        }
        model.advance(to: self.epoch.duration(to: .now))
        model.transition(expanded: model.isExpanded, live: self.configuration.showsLiveActivity)
        self.samplePointer()
    }

    private func show(at placement: NotchPlacement, player: PlayerService, auth: AuthService) {
        let model = NotchPlayerViewModel(placement: placement, showsLiveActivity: self.configuration.showsLiveActivity)
        let frame = NotchGeometry.panelRect(for: placement)
        let panel = NotchPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.acceptsMouseMovedEvents = true
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.identifier = NSUserInterfaceItemIdentifier(AccessibilityID.NotchPlayer.container)
        let hostingView = Self.makeHostingView(model: model, player: player, auth: auth) { [weak panel, weak self] isSeeking in
            panel?.isSeeking = isSeeking
            self?.samplePointer()
        }
        panel.contentView = hostingView
        self.model = model
        self.panel = panel
        panel.orderFrontRegardless()
        self.monitorPointer()
        self.samplePointer()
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

    private func monitorPointer() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .leftMouseUp, .rightMouseUp, .otherMouseUp]
        self.globalPointerMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated { self?.samplePointer() }
        }
        self.localPointerMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated { self?.samplePointer() }
            return event
        }
        self.pointerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled, let interval = self?.samplingInterval {
                do {
                    try await Task.sleep(for: interval)
                } catch {
                    return
                }
                self?.samplePointer()
            }
        }
    }

    private var samplingInterval: Duration {
        self.hover.isPending || self.model?.motion != nil ? .milliseconds(16) : .milliseconds(50)
    }

    private func samplePointer() {
        guard let model = self.model, let panel = self.panel else { return }
        let cursor = NSEvent.mouseLocation
        let now = self.epoch.duration(to: .now)
        let dragging = panel.isSeeking || NSEvent.pressedMouseButtons != 0
        model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if model.motion != nil {
            model.advance(to: now)
        }
        self.hover.update(
            cursor: cursor, now: now, collapsed: NotchGeometry.collapsedRect(for: model.placement, live: model.showsLiveActivity),
            expanded: NotchGeometry.expandedRect(for: model.placement), dragging: dragging
        )
        if self.hover.isExpanded != model.isExpanded {
            if self.hover.isExpanded {
                HapticService.toggle()
            }
            model.advance(to: now)
            model.transition(expanded: self.hover.isExpanded, live: model.showsLiveActivity)
        }
        if panel.isSeeking || (model.motion != nil && !model.isExpanded) {
            return
        }
        let shouldIgnore = !model.presentation.surface.contains(cursor)
        if panel.ignoresMouseEvents != shouldIgnore {
            panel.ignoresMouseEvents = shouldIgnore
        }
    }

    private func removePanel() {
        self.pointerTask?.cancel()
        self.pointerTask = nil
        if let global = self.globalPointerMonitor {
            NSEvent.removeMonitor(global)
        }
        if let local = self.localPointerMonitor {
            NSEvent.removeMonitor(local)
        }
        self.globalPointerMonitor = nil
        self.localPointerMonitor = nil
        self.hover = NotchHover()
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
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }
}
