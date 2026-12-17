import SwiftUI

enum NotchAnimation {
    static let openResponse = 0.30
    static let openDamping = 0.78
    static let closeResponse = 0.26
    static let closeDamping = 0.92
    static let contentOpenDelay = 0.04
    static let contentOpenDuration = 0.16
    static let contentCloseDuration = 0.10
    static let contentOpenScale = 0.96
    static let contentOpenBlur = 4.0
    static let contentCloseScale = 0.97

    static func silhouette(expanded: Bool) -> Animation {
        expanded ? .spring(response: self.openResponse, dampingFraction: self.openDamping)
            : .spring(response: self.closeResponse, dampingFraction: self.closeDamping)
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

    init(placement: NotchPlacement, expanded: Bool, live: Bool, textWidth: CGFloat? = nil) {
        self.rect = expanded ? NotchGeometry.expandedRect(for: placement)
            : NotchGeometry.collapsedRect(for: placement, live: live, textWidth: textWidth)
        self.topRadius = expanded ? 16 : 6
        self.bottomRadius = expanded ? 24 : 9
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

    func contains(_ cursor: CGPoint, transitioningFrom source: Self?) -> Bool {
        self.contains(cursor) || source?.contains(cursor) == true
    }
}
