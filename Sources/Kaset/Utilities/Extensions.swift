import Foundation
import SwiftUI

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension TimeInterval {
    var formattedDuration: String {
        let totalSeconds = Int(self)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%d:%02d", minutes, seconds)
    }
}

extension URL {
    var highQualityThumbnailURL: URL? {
        self.highQualityThumbnailURL(minimumPixels: 226)
    }

    func highQualityThumbnailURL(minimumPixels: Int) -> URL? {
        guard let host = self.host,
              ["ytimg.com", "googleusercontent.com"].contains(where: { host == $0 || host.hasSuffix(".\($0)") })
        else { return self }
        let url = self.absoluteString
        let sizes = /w([0-9]+)-h([0-9]+)/
        guard let match = url.firstMatch(of: sizes), let width = Int(match.1), let height = Int(match.2),
              width == height, width < minimumPixels
        else { return self }
        var sized = url
        sized.replaceSubrange(match.range, with: "w\(minimumPixels)-h\(minimumPixels)")
        return URL(string: sized)
    }
}

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else {
            return nil
        }

        let length = hexSanitized.count
        switch length {
        case 6:
            let red = Double((rgb >> 16) & 0xFF) / 255.0
            let green = Double((rgb >> 8) & 0xFF) / 255.0
            let blue = Double(rgb & 0xFF) / 255.0
            self.init(red: red, green: green, blue: blue)
        case 8:
            let red = Double((rgb >> 16) & 0xFF) / 255.0
            let green = Double((rgb >> 8) & 0xFF) / 255.0
            let blue = Double(rgb & 0xFF) / 255.0
            let alpha = Double((rgb >> 24) & 0xFF) / 255.0
            self.init(red: red, green: green, blue: blue, opacity: alpha)
        default:
            return nil
        }
    }
}

extension String {
    var nonEmpty: String? {
        self.isEmpty ? nil : self
    }
}
