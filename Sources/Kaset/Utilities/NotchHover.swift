import CoreGraphics

struct NotchHover {
    static let enterDelay = Duration.milliseconds(30)
    static let exitDelay = Duration.milliseconds(180)
    static let enterSlop: CGFloat = 4

    private(set) var isExpanded = false
    private var since: Duration?

    var deadline: Duration? {
        self.since.map { $0 + self.delay }
    }

    private var delay: Duration {
        self.isExpanded ? Self.exitDelay : Self.enterDelay
    }

    mutating func update(cursor: CGPoint, now: Duration, collapsed: CGRect, expanded: CGRect, dragging: Bool) {
        let entered = collapsed.insetBy(dx: -Self.enterSlop, dy: -Self.enterSlop).contains(cursor)
        let inside = expanded.contains(cursor) || (cursor.y == expanded.maxY && cursor.x >= expanded.minX && cursor.x <= expanded.maxX)
        let shouldTransition = self.isExpanded ? !inside : (entered && !dragging)
        guard shouldTransition else {
            self.since = nil
            return
        }
        let since = self.since ?? now
        self.since = since
        if now - since >= self.delay, !dragging {
            self.isExpanded.toggle()
            self.since = nil
        }
    }
}
