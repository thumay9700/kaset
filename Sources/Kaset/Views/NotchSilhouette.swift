import SwiftUI

struct NotchMotion {
    static let response = 0.38
    static let damping = 0.8
    static let duration = Duration.milliseconds(550)
    static let openDelay = 0.075
    static let openFade = 0.18
    static let closeFade = 0.12
    private static let spring = Spring(response: Self.response, dampingRatio: Self.damping)

    let start: Duration
    let from: NotchSurface
    let to: NotchSurface
    let fromOpacity: Double
    let isOpening: Bool

    func presentation(at now: Duration) -> (surface: NotchSurface, opacity: Double) {
        let elapsed = now - self.start
        guard elapsed < Self.duration else { return (self.to, self.isOpening ? 1 : 0) }
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        let progress = Self.spring.value(target: 1.0, time: seconds)
        let fade = self.isOpening ? (seconds - Self.openDelay) / Self.openFade : seconds / Self.closeFade
        let t = min(1, max(0, fade))
        let eased = t * t * (3 - 2 * t)
        let targetOpacity = self.isOpening ? 1.0 : 0.0
        return (self.from.interpolated(to: self.to, progress: progress), self.fromOpacity + (targetOpacity - self.fromOpacity) * eased)
    }
}

struct NotchSilhouette: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(self.topRadius, self.bottomRadius) }
        set { (self.topRadius, self.bottomRadius) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let top = min(max(0, self.topRadius), rect.width / 4, rect.height / 2)
        let bottom = min(max(0, self.bottomRadius), rect.width / 2 - top, rect.height - top)
        let left = rect.minX + top
        let right = rect.maxX - top
        let ceiling = rect.minY
        let floor = rect.maxY
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: ceiling))
            path.addLine(to: CGPoint(x: rect.maxX, y: ceiling))
            path.addQuadCurve(to: CGPoint(x: right, y: ceiling + top), control: CGPoint(x: right, y: ceiling))
            path.addLine(to: CGPoint(x: right, y: floor - bottom))
            path.addQuadCurve(to: CGPoint(x: right - bottom, y: floor), control: CGPoint(x: right, y: floor))
            path.addLine(to: CGPoint(x: left + bottom, y: floor))
            path.addQuadCurve(to: CGPoint(x: left, y: floor - bottom), control: CGPoint(x: left, y: floor))
            path.addLine(to: CGPoint(x: left, y: ceiling + top))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: ceiling), control: CGPoint(x: left, y: ceiling))
            path.closeSubpath()
        }
    }
}

struct NotchSurface: Equatable {
    let rect: CGRect
    let topRadius: CGFloat
    let bottomRadius: CGFloat

    init(placement: NotchPlacement, expanded: Bool, live: Bool) {
        self.rect = expanded ? NotchGeometry.expandedRect(for: placement) : NotchGeometry.collapsedRect(for: placement, live: live)
        self.topRadius = expanded ? 16 : 6
        self.bottomRadius = expanded ? 24 : 9
    }

    private init(rect: CGRect, topRadius: CGFloat, bottomRadius: CGFloat) {
        self.rect = rect
        self.topRadius = topRadius
        self.bottomRadius = bottomRadius
    }

    var shape: NotchSilhouette {
        NotchSilhouette(topRadius: self.topRadius, bottomRadius: self.bottomRadius)
    }

    func contains(_ cursor: CGPoint) -> Bool {
        guard cursor.y <= self.rect.maxY, cursor.y >= self.rect.minY,
              cursor.x >= self.rect.minX, cursor.x <= self.rect.maxX else { return false }
        let point = CGPoint(x: cursor.x - self.rect.minX, y: max(0.01, self.rect.maxY - cursor.y))
        return self.shape.path(in: CGRect(origin: .zero, size: self.rect.size)).contains(point)
    }

    func interpolated(to target: Self, progress: CGFloat) -> Self {
        let width = self.rect.width + (target.rect.width - self.rect.width) * progress
        let height = self.rect.height + (target.rect.height - self.rect.height) * progress
        let center = self.rect.midX + (target.rect.midX - self.rect.midX) * progress
        return Self(
            rect: CGRect(x: center - width / 2, y: self.rect.maxY - height, width: width, height: height),
            topRadius: self.topRadius + (target.topRadius - self.topRadius) * progress,
            bottomRadius: self.bottomRadius + (target.bottomRadius - self.bottomRadius) * progress
        )
    }
}
