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
    var showsSong: Bool
    private(set) var measuredSongWidth: CGFloat = 0
    var isExpanded = false
    private(set) var keepsClosingControls = false
    private(set) var transitionSource: NotchSurface?
    private var transitionID = 0

    var collapsedTextWidth: CGFloat? {
        self.showsSong ? self.measuredSongWidth : nil
    }

    var surface: NotchSurface {
        NotchSurface(placement: self.placement, expanded: self.isExpanded, live: self.showsLiveActivity, textWidth: self.collapsedTextWidth)
    }

    func transition(expanded: Bool, live: Bool, song: Bool, width: CGFloat? = nil, onSettled: @escaping () -> Void) {
        let width = width ?? self.measuredSongWidth
        guard expanded != self.isExpanded || live != self.showsLiveActivity || song != self.showsSong || width != self.measuredSongWidth else { return }
        if expanded == self.isExpanded, expanded {
            self.showsLiveActivity = live
            self.showsSong = song
            self.measuredSongWidth = width
            return
        }
        self.transitionID += 1
        let id = self.transitionID
        self.transitionSource = self.keepsClosingControls ? self.transitionSource : self.surface
        self.keepsClosingControls = !expanded && (self.isExpanded || self.keepsClosingControls)
        let opensOrWidens = expanded || (!self.isExpanded && !self.keepsClosingControls && song)
        let animation = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : NotchAnimation.silhouette(expanded: opensOrWidens)
        withAnimation(animation, completionCriteria: .removed) {
            self.isExpanded = expanded
            self.showsLiveActivity = live
            self.showsSong = song
            self.measuredSongWidth = width
        } completion: { [weak self] in
            guard let self, self.transitionID == id else { return }
            self.transitionSource = nil
            self.keepsClosingControls = false
            onSettled()
        }
    }

    func relocate(to placement: NotchPlacement) {
        self.transitionID += 1
        self.transitionSource = nil
        self.keepsClosingControls = false
        self.isExpanded = false
        self.placement = placement
    }

    init(placement: NotchPlacement, showsLiveActivity: Bool, showsSong: Bool = false) {
        self.placement = placement
        self.showsLiveActivity = showsLiveActivity
        self.showsSong = showsSong
    }
}

@MainActor
final class NotchPlayerWindowController {
    struct Configuration: Equatable {
        let isEnabled: Bool
        let allowsSynthetic: Bool
        let showsLiveActivity: Bool
        let showsSong: Bool
    }

    static let shared = NotchPlayerWindowController()

    private var configuration = Configuration(isEnabled: false, allowsSynthetic: false, showsLiveActivity: false, showsSong: false)
    private var player: PlayerService?
    private var auth: AuthService?
    private var panel: NotchPanel?
    private var model: NotchPlayerViewModel?
    private let epoch = ContinuousClock.now
    private var hover = NotchHover()
    private var hoverTask: Task<Void, Never>?
    private var scheduledDeadline: Duration?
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
            self.scheduleHoverCheck(at: nil)
            self.hover = NotchHover()
            model.relocate(to: placement)
            let frame = NotchGeometry.panelRect(for: placement)
            if panel.frame != frame {
                panel.setFrame(frame, display: true)
            }
        }
        model.transition(expanded: model.isExpanded, live: self.configuration.showsLiveActivity, song: self.configuration.showsSong) { [weak self] in
            self?.updateClickThrough()
        }
        self.samplePointer()
    }

    private func show(at placement: NotchPlacement, player: PlayerService, auth: AuthService) {
        let model = NotchPlayerViewModel(
            placement: placement, showsLiveActivity: self.configuration.showsLiveActivity, showsSong: self.configuration.showsSong
        )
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
        } onSongWidthChanged: { [weak self] width in
            self?.updateSongWidth(width)
        }
        panel.contentView = hostingView
        self.model = model
        self.panel = panel
        panel.orderFrontRegardless()
        self.monitorPointer()
        self.samplePointer()
    }

    private func updateSongWidth(_ width: CGFloat) {
        guard let model = self.model, model.showsSong else { return }
        model.transition(expanded: model.isExpanded, live: model.showsLiveActivity, song: true, width: width) { [weak self] in
            self?.updateClickThrough()
        }
        self.samplePointer()
    }

    static func makeHostingView(
        model: NotchPlayerViewModel, player: PlayerService, auth: AuthService,
        onSeekEditingChanged: ((Bool) -> Void)? = nil, onSongWidthChanged: ((CGFloat) -> Void)? = nil
    ) -> NotchHostingView {
        let content = NotchPlayerView(
            model: model, player: player, auth: auth, onSeekEditingChanged: onSeekEditingChanged, onSongWidthChanged: onSongWidthChanged
        )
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
    }

    private func samplePointer() {
        guard let model = self.model, let panel = self.panel else { return }
        let cursor = NSEvent.mouseLocation
        let now = self.epoch.duration(to: .now)
        let dragging = panel.isSeeking || NSEvent.pressedMouseButtons != 0
        self.hover.update(
            cursor: cursor, now: now, collapsed: NotchGeometry.collapsedRect(for: model.placement, live: model.showsLiveActivity, textWidth: model.collapsedTextWidth),
            expanded: NotchGeometry.expandedRect(for: model.placement), dragging: dragging
        )
        if self.hover.isExpanded != model.isExpanded {
            if self.hover.isExpanded {
                HapticService.toggle()
            }
            model.transition(expanded: self.hover.isExpanded, live: model.showsLiveActivity, song: model.showsSong) { [weak self] in
                self?.updateClickThrough()
            }
        }
        let deadline = self.hover.deadline
        self.scheduleHoverCheck(at: dragging && (deadline ?? now) <= now ? nil : deadline)
        self.updateClickThrough()
    }

    private func scheduleHoverCheck(at deadline: Duration?) {
        guard deadline != self.scheduledDeadline else { return }
        self.hoverTask?.cancel()
        self.scheduledDeadline = deadline
        self.hoverTask = deadline.map { deadline in
            Task { @MainActor [weak self, epoch = self.epoch] in
                do {
                    try await Task.sleep(until: epoch.advanced(by: deadline), clock: .continuous)
                } catch {
                    return
                }
                guard !Task.isCancelled, let self else { return }
                self.scheduledDeadline = nil
                self.hoverTask = nil
                self.samplePointer()
            }
        }
    }

    private func updateClickThrough() {
        guard let model = self.model, let panel = self.panel, !panel.isSeeking else { return }
        let hit = model.surface.contains(NSEvent.mouseLocation, transitioningFrom: model.transitionSource)
        if !hit, model.keepsClosingControls, !panel.ignoresMouseEvents {
            return
        }
        if panel.ignoresMouseEvents == hit {
            panel.ignoresMouseEvents = !hit
        }
    }

    private func removePanel() {
        self.scheduleHoverCheck(at: nil)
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
