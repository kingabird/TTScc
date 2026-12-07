import AppKit
import SwiftUI

struct BorderlessSidebarToolbar: ViewModifier {
    @Binding var visibility: NavigationSplitViewVisibility

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.background(
                WindowAccessor { window in
                    // Keep SwiftUI's own toolbar item and tracking separator in place.
                    // Its hosted button ignores isBordered, so replace only that view.
                    guard let item = window?.toolbar?.items.first(where: {
                        $0.itemIdentifier.rawValue == "com.apple.SwiftUI.navigationSplitView.toggleSidebar"
                    }) else { return }

                    let button: BorderlessSidebarButton
                    if let existing = item.view as? BorderlessSidebarButton {
                        button = existing
                    } else {
                        button = BorderlessSidebarButton()
                        item.view = button
                    }
                    item.isBordered = false
                    let title = visibility == .detailOnly ? "显示侧栏" : "隐藏侧栏"
                    button.toolTip = title
                    button.setAccessibilityLabel(title)
                    button.onToggle = {
                        withAnimation {
                            visibility = visibility == .detailOnly ? .all : .detailOnly
                        }
                    }
                }
            )
        } else {
            content
        }
    }
}

private final class BorderlessSidebarButton: NSButton {
    var onToggle: (() -> Void)?

    init() {
        super.init(frame: .zero)
        image = NSImage(systemSymbolName: "sidebar.left", accessibilityDescription: nil)
        symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        imagePosition = .imageOnly
        isBordered = false
        setButtonType(.momentaryPushIn)
        target = self
        action = #selector(toggleSidebar)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func toggleSidebar() {
        onToggle?()
    }
}
