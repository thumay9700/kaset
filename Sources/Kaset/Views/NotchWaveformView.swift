import SwiftUI

struct NotchWaveformView: View {
    var body: some View {
        EqualizerView()
            .frame(width: 14, height: 13)
            .accessibilityHidden(true)
    }
}
