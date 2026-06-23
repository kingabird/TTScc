import SwiftUI

struct GenerationProgressView: View {
    @Bindable var store: TaskStore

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
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))

            if !store.currentSegmentPreview.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("当前分段")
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

            if !store.generationSegmentProgresses.isEmpty || !store.logs.isEmpty {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if !store.generationSegmentProgresses.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("分段生成进度")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)

                                ForEach(store.generationSegmentProgresses) { segment in
                                    SegmentProgressRow(segment: segment)
                                }
                            }
                        }

                        if !store.logs.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("关键日志")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)

                                ForEach(Array(store.logs.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                    .padding(10)
                }
                .frame(minHeight: 120, maxHeight: 220)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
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

private struct SegmentProgressRow: View {
    let segment: GenerationSegmentProgress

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
            } else {
                ProgressView()
                    .progressViewStyle(.linear)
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
            .secondary
        case .running:
            .accentColor
        case .completed:
            .green
        }
    }
}
