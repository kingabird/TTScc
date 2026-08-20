import SwiftUI

struct ActionPopoverItem: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    var role: ButtonRole?
    var isDisabled: Bool = false
    var action: () -> Void
}

struct ActionPopoverButton: View {
    let title: String
    let systemImage: String
    var showsTitle = true
    let items: [ActionPopoverItem]
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            if showsTitle {
                Label(title, systemImage: systemImage)
            } else {
                Image(systemName: systemImage)
                    .frame(width: 24, height: 24)
            }
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(items) { item in
                    ActionPopoverRow(item: item) {
                        isPresented = false
                        item.action()
                    }
                }
            }
            .padding(8)
            .frame(width: 180, alignment: .leading)
        }
    }
}

private struct ActionPopoverRow: View {
    let item: ActionPopoverItem
    var action: () -> Void
    @Environment(\.themePalette) private var palette
    @State private var isHovered = false

    var body: some View {
        Button(role: item.role, action: action) {
            Label(item.title, systemImage: item.systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.borderless)
        .disabled(item.isDisabled)
        .foregroundStyle(foregroundStyle)
        .background(backgroundShape)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .onHover { isHovered = $0 }
        .opacity(item.isDisabled ? 0.45 : 1)
    }

    private var foregroundStyle: Color {
        item.role == .destructive ? palette.statusError : palette.textPrimary
    }

    @ViewBuilder
    private var backgroundShape: some View {
        if isHovered && !item.isDisabled {
            RoundedRectangle(cornerRadius: 6)
                .fill(palette.accentSoft)
        }
    }
}
