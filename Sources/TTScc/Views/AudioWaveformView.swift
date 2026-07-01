import SwiftUI

struct AudioWaveformView: View {
    let peaks: [Double]
    let progress: Double
    let isEnabled: Bool
    var onSeek: (Double) -> Void

    private var displayPeaks: [Double] {
        peaks.isEmpty ? Array(repeating: 0.08, count: 32) : peaks
    }

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                guard !displayPeaks.isEmpty else { return }

                let clampedProgress = min(1, max(0, progress))
                let progressX = size.width * clampedProgress
                let barWidth = max(1, size.width / CGFloat(displayPeaks.count) * 0.55)
                let step = size.width / CGFloat(displayPeaks.count)
                let centerY = size.height / 2
                let minimumHeight: CGFloat = 2

                for (index, peak) in displayPeaks.enumerated() {
                    let normalizedPeak = min(1, max(0, peak))
                    let barHeight = max(minimumHeight, size.height * CGFloat(normalizedPeak))
                    let originX = CGFloat(index) * step + (step - barWidth) / 2
                    let rect = CGRect(
                        x: originX,
                        y: centerY - barHeight / 2,
                        width: barWidth,
                        height: barHeight
                    )
                    let path = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                    let baseColor = isEnabled ? Color.secondary.opacity(0.24) : Color.secondary.opacity(0.18)
                    let playedColor = isEnabled ? Color.secondary.opacity(0.48) : Color.secondary.opacity(0.18)
                    context.fill(path, with: .color(originX <= progressX ? playedColor : baseColor))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onEnded { value in
                    guard isEnabled, proxy.size.width > 0 else { return }
                    let progress = min(1, max(0, value.location.x / proxy.size.width))
                    onSeek(progress)
                }
            )
        }
        .background(Color.secondary.opacity(isEnabled ? 0.06 : 0.08), in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.secondary.opacity(isEnabled ? 0.12 : 0.16), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}
