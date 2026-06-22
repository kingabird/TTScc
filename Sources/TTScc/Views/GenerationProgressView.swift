import SwiftUI

struct GenerationProgressView: View {
    @Bindable var store: TaskStore

    private var progress: Double {
        guard store.totalSegments > 0 else { return 0 }
        return Double(store.completedSegments) / Double(store.totalSegments)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(phaseText, systemImage: phaseImage)
                    .font(.headline)
                Spacer()
                Text("\(store.completedSegments) / \(store.totalSegments)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: progress)

            if !store.currentSegmentPreview.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Current Segment")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(store.currentSegmentPreview)
                        .lineLimit(4)
                        .textSelection(.enabled)
                }
            }

            if let outputPath = store.finalOutputPath, store.phase == .completed {
                Label(outputPath, systemImage: "checkmark.circle")
                    .foregroundStyle(.green)
                    .textSelection(.enabled)
            }

            if let message = store.errorMessage, store.phase == .failed {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }

            if !store.logs.isEmpty {
                ScrollView {
                    Text(store.logs.joined(separator: "\n"))
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
                .frame(minHeight: 160, maxHeight: 260)
                .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var phaseText: String {
        switch store.phase {
        case .idle:
            "Idle"
        case .splitting:
            "Splitting"
        case .generatingSegments:
            "Generating segments"
        case .concatenating:
            "Concatenating"
        case .completed:
            "Completed"
        case .failed:
            "Failed"
        case .cancelled:
            "Cancelled"
        }
    }

    private var phaseImage: String {
        switch store.phase {
        case .idle:
            "circle"
        case .splitting:
            "scissors"
        case .generatingSegments:
            "waveform"
        case .concatenating:
            "waveform.path"
        case .completed:
            "checkmark.circle"
        case .failed:
            "exclamationmark.triangle"
        case .cancelled:
            "stop.circle"
        }
    }
}
