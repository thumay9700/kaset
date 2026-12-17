import CoreGraphics

struct NotchHover {
    static let enterDelay = Duration.milliseconds(60)
    static let exitDelay = Duration.milliseconds(250)
    static let enterSlop: CGFloat = 4

    private(set) var isExpanded = false
    private var since: Duration?

    var isPending: Bool {
        self.since != nil
    }

    mutating func update(cursor: CGPoint, now: Duration, collapsed: CGRect, expanded: CGRect, dragging: Bool) {
        let entered = collapsed.insetBy(dx: -Self.enterSlop, dy: -Self.enterSlop).contains(cursor)
        let inside = expanded.contains(cursor) || (cursor.y == expanded.maxY && cursor.x >= expanded.minX && cursor.x <= expanded.maxX)
        guard self.isExpanded ? !inside : entered && !dragging else {
            self.since = nil
            return
        }
        let since = self.since ?? now
        self.since = since
        let delay = self.isExpanded ? Self.exitDelay : Self.enterDelay
        if now - since >= delay, !dragging {
            self.isExpanded.toggle()
            self.since = nil
        }
    }
}
