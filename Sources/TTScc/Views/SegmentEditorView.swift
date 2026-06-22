import SwiftUI

struct SegmentEditorView: View {
    @Bindable var store: TaskStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Edit Segments")
                        .font(.title2.weight(.semibold))
                    Text("\(store.segments.count) segments")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.addSegment(after: nil)
                } label: {
                    Label("Add Segment", systemImage: "plus")
                }
                Button {
                    store.selectedStep = .generate
                    store.saveRecentTask()
                } label: {
                    Label("Generate", systemImage: "arrow.right")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!hasGeneratableSegments)
            }

            if store.segments.isEmpty {
                ContentUnavailableView("No Segments", systemImage: "text.page", description: Text("Import text and split it, or add a segment manually."))
                Button {
                    store.addSegment(after: nil)
                } label: {
                    Label("Add Segment", systemImage: "plus")
                }
            } else {
                List {
                    ForEach(store.segments) { segment in
                        SegmentRow(store: store, segment: segment)
                            .listRowSeparator(.visible)
                    }
                    .onDelete { offsets in
                        store.deleteSegments(at: offsets)
                    }
                }
                .listStyle(.inset)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Segment")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(characterCount) chars")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button(role: .destructive) {
                    if let index = store.segments.firstIndex(where: { $0.id == segment.id }) {
                        store.deleteSegments(at: IndexSet(integer: index))
                    }
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Delete segment")
            }

            TextEditor(text: textBinding)
                .font(.body)
                .frame(minHeight: 72)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.quaternary.opacity(0.2), in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(.vertical, 6)
    }
}
