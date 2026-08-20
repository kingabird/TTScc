import SwiftUI

struct GenerationProgressView: View {
    @Bindable var store: TaskStore
    var showsDiagnosticLogs = true
    @Environment(\.themePalette) private var palette

    private var progress: Double {
        guard store.totalSegments > 0 else { return 0 }
        return Double(store.completedSegments) / Double(store.totalSegments)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(phaseText, systemImage: phaseImage)
                        .font(.headline)
                    Spacer()
                    Text(progressText)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(palette.accent)
            }
            .padding(12)
            .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))

            if let message = store.errorMessage, store.phase == .failed {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.statusError)
                    .textSelection(.enabled)
            }

            if showsDiagnosticLogs {
                DiagnosticLogView(store: store)
            }
        }
    }

    private var progressText: String {
        guard store.totalSegments > 0 else { return "0 / 0" }
        return "\(store.completedSegments) / \(store.totalSegments)"
    }

    private var phaseText: String {
        switch store.phase {
        case .idle:
            "待生成"
        case .splitting:
            "正在拆分"
        case .generatingSegments:
            "正在生成音频"
        case .awaitingConcat:
            "等待合成"
        case .concatenating:
            "正在合并音频"
        case .completed:
            "生成完成"
        case .failed:
            "生成失败"
        case .cancelled:
            "已取消"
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
        case .awaitingConcat:
            "waveform.badge.checkmark"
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

struct DiagnosticLogView: View {
    @Bindable var store: TaskStore
    @Environment(\.themePalette) private var palette
    @State private var showLogs = false

    var body: some View {
        if !store.logs.isEmpty {
            DisclosureGroup("诊断日志", isExpanded: $showLogs) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(store.logs.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 8)
            }
            .padding(10)
            .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

private struct SegmentProgressRow: View {
    let segment: GenerationSegmentProgress
    @Environment(\.themePalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(String(format: "%02d", segment.ordinal))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(statusColor)
                    .frame(width: 26, alignment: .leading)

                Text(segment.text)
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer()

                Text(statusText)
                    .font(.caption2)
                    .foregroundStyle(statusColor)
            }

            if let progress = segment.progress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(palette.accent)
            } else {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(palette.accent)
            }
        }
    }

    private var statusText: String {
        switch segment.status {
        case .pending:
            "等待"
        case .running:
            "生成中"
        case .completed:
            "完成"
        }
    }

    private var statusColor: Color {
        switch segment.status {
        case .pending:
            palette.textSecondary
        case .running:
            palette.accent
        case .completed:
            palette.statusSuccess
        }
    }
}
