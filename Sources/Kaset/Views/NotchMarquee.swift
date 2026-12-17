import SwiftUI

struct NotchSongText: Equatable, Hashable {
    let title: String
    let artist: String

    var label: String {
        self.artist.isEmpty ? self.title : "\(self.title), \(self.artist)"
    }

    var text: Text {
        var value = AttributedString(self.title)
        value.font = .system(size: 12, weight: .semibold)
        value.foregroundColor = .primary
        if !self.artist.isEmpty {
            var byline = AttributedString(" • \(self.artist)")
            byline.font = .system(size: 12, weight: .regular)
            byline.foregroundColor = .secondary
            value += byline
        }
        return Text(value)
    }
}

struct NotchMarquee: View {
    let text: Text
    let scrolls: Bool
    var onMeasure: ((CGFloat) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var intrinsicWidth: CGFloat = 0

    var body: some View {
        self.text.lineLimit(1)
            .hidden()
            .overlay {
                GeometryReader { proxy in
                    self.display(in: proxy.size.width)
                        .frame(maxHeight: .infinity, alignment: .center)
                }
            }
            .background(alignment: .leading) {
                self.text.fixedSize()
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                        self.intrinsicWidth = width
                        self.onMeasure?(width)
                    }
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func display(in width: CGFloat) -> some View {
        if let plan = NotchMarqueePlan(textWidth: self.intrinsicWidth, slotWidth: width, enabled: self.scrolls && !self.reduceMotion) {
            ScrollingNotchText(text: self.text, plan: plan, width: width)
                .id(plan)
        } else {
            self.text.lineLimit(1)
                .truncationMode(.tail)
                .frame(width: width, alignment: .leading)
        }
    }
}

private struct ScrollingNotchText: View {
    let text: Text
    let plan: NotchMarqueePlan
    let width: CGFloat

    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation) { context in
            HStack(spacing: NotchMarqueePlan.gap) {
                self.text.fixedSize()
                self.text.fixedSize()
            }
            .fixedSize()
            .offset(x: self.plan.offset(at: context.date.timeIntervalSince(self.start)))
            .frame(width: self.width, alignment: .leading)
            .mask { self.edgeMask }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var edgeMask: some View {
        let stop = min(0.5, NotchMarqueePlan.edgeFade / max(self.width, 1))
        return LinearGradient(
            stops: [.init(color: .clear, location: 0), .init(color: .black, location: stop),
                    .init(color: .black, location: 1 - stop), .init(color: .clear, location: 1)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}
