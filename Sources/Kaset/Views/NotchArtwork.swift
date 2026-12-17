import SwiftUI

struct NotchArtwork: View {
    let song: Song
    let size: CGFloat
    let pixels: Int
    let cornerRadius: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var loaded: Loaded?

    private struct Request: Equatable {
        let source: URL?
        let sharp: URL?
        let fallback: URL?
        let target: CGSize
    }

    private struct Loaded {
        let request: Request
        let image: NSImage
    }

    var body: some View {
        let source = self.song.thumbnailURL
        let request = Request(
            source: source, sharp: source?.highQualityThumbnailURL(minimumPixels: self.pixels), fallback: self.song.fallbackThumbnailURL,
            target: CGSize(width: self.pixels, height: self.pixels)
        )
        let image = self.loaded.flatMap { $0.request == request ? $0.image : nil } ?? self.cachedArtwork(for: request)
        ZStack {
            Rectangle().fill(.quaternary)
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .id(ObjectIdentifier(image))
                    .transition(.opacity)
            } else {
                Image(systemName: "music.note").foregroundStyle(.secondary)
            }
        }
        .frame(width: self.size, height: self.size)
        .clipShape(RoundedRectangle(cornerRadius: self.cornerRadius, style: .continuous))
        .animation(self.reduceMotion ? nil : .easeInOut(duration: 0.15), value: image)
        .task(id: request) {
            if let image = await Self.load(request), !Task.isCancelled {
                self.loaded = Loaded(request: request, image: image)
            }
        }
    }

    private func cachedArtwork(for request: Request) -> NSImage? {
        let cache = ImageCache.shared
        if let sharp = request.sharp, let image = cache.cachedImage(for: sharp, targetSize: request.target) {
            return image
        }
        let previewSizes: [CGFloat] = [48, 40, 32]
        for url in [request.source, request.source?.highQualityThumbnailURL, request.fallback].compactMap(\.self) {
            if let image = cache.cachedImage(for: url) {
                return image
            }
            for size in previewSizes {
                if let image = cache.cachedImage(for: url, targetSize: CGSize(width: size, height: size)) {
                    return image
                }
            }
        }
        return nil
    }

    private static func load(_ request: Request) async -> NSImage? {
        var tried = Set<URL>()
        for url in [request.sharp, request.source, request.fallback].compactMap(\.self) where tried.insert(url).inserted {
            guard !Task.isCancelled else { return nil }
            if let image = await ImageCache.shared.image(for: url, targetSize: request.target) {
                return image
            }
        }
        return nil
    }
}
