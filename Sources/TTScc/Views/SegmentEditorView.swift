import SwiftUI

struct SegmentEditorView: View {
    @Bindable var store: TaskStore

    private var nonEmptySegmentCount: Int {
        store.segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("编辑分段")
                        .font(.title2.weight(.semibold))
                    Text("\(store.segments.count) 个分段，\(nonEmptySegmentCount) 个可生成")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.addSegment(after: nil)
                } label: {
                    Label("新增分段", systemImage: "plus")
                }
            }

            if store.segments.isEmpty {
                ContentUnavailableView("暂无分段", systemImage: "text.page", description: Text("导入文本并拆分，或手动新增分段。"))
                Button {
                    store.addSegment(after: nil)
                } label: {
                    Label("新增分段", systemImage: "plus")
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(store.segments.enumerated()), id: \.element.id) { index, segment in
                            SegmentRow(store: store, segment: segment, ordinal: index + 1)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.visible)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Button {
                    store.selectedStep = .import
                    store.saveRecentTask()
                } label: {
                    Label("上一步", systemImage: "arrow.left")
                }

                Spacer()

                Button {
                    store.selectedStep = .generate
                    store.saveRecentTask()
                } label: {
                    Label("下一步", systemImage: "arrow.right")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!hasGeneratableSegments)
            }
        }
        .padding(24)
    }

    private var hasGeneratableSegments: Bool {
        store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

private struct SegmentRow: View {
    @Bindable var store: TaskStore
    let segment: Segment
    let ordinal: Int
    @State private var isHovered = false

    private var textBinding: Binding<String> {
        Binding(
            get: {
                store.segments.first(where: { $0.id == segment.id })?.text ?? ""
            },
            set: { newValue in
                store.updateSegment(segment.id, text: newValue)
            }
        )
    }

    private var characterCount: Int {
        store.segments.first(where: { $0.id == segment.id })?.text.count ?? 0
    }

    private var trimmedTextIsEmpty: Bool {
        (store.segments.first(where: { $0.id == segment.id })?.text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(format: "%02d", ordinal))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(trimmedTextIsEmpty ? .secondary : Color.accentColor)
                .frame(width: 34, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(trimmedTextIsEmpty ? Color.secondary.opacity(0.12) : Color.accentColor.opacity(0.12))
                )

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Label(trimmedTextIsEmpty ? "空分段" : "分段文本", systemImage: trimmedTextIsEmpty ? "exclamationmark.circle" : "text.alignleft")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(trimmedTextIsEmpty ? .orange : .secondary)

                    Text("\(characterCount) 字")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button {
                        store.addSegment(after: segment.id)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.borderless)
                    .help("在此段后新增分段")

                    Button(role: .destructive) {
                        deleteSegment()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .help("删除分段")
                    .opacity(isHovered ? 1 : 0.58)
                }

                TextEditor(text: textBinding)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(minHeight: 86)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(trimmedTextIsEmpty ? Color.orange.opacity(0.35) : Color.secondary.opacity(0.18), lineWidth: 1)
                    }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovered ? Color.accentColor.opacity(0.08) : Color(nsColor: .controlBackgroundColor))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isHovered ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.14), lineWidth: 1)
        }
        .padding(.horizontal, 2)
        .onHover { isHovered = $0 }
        .contextMenu {
            Button {
                store.addSegment(after: segment.id)
            } label: {
                Label("在后面新增分段", systemImage: "plus")
            }

            Button(role: .destructive) {
                deleteSegment()
            } label: {
                Label("删除分段", systemImage: "trash")
            }
        }
    }

    private func deleteSegment() {
        if let index = store.segments.firstIndex(where: { $0.id == segment.id }) {
            store.deleteSegments(at: IndexSet(integer: index))
        }
    }
}
