import AppKit
import SwiftUI

struct WindowAccessor: NSViewRepresentable {
    var onWindowChange: (NSWindow?) -> Void

    func makeNSView(context: Context) -> AccessorView {
        let view = AccessorView()
        view.onWindowChange = onWindowChange
        return view
    }

    func updateNSView(_ nsView: AccessorView, context: Context) {
        nsView.onWindowChange = onWindowChange
        nsView.notifyWindowChange()
    }

    final class AccessorView: NSView {
        var onWindowChange: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            notifyWindowChange()
        }

        func notifyWindowChange() {
            let currentWindow = window
            DispatchQueue.main.async { [weak self] in
                self?.onWindowChange?(currentWindow)
            }
        }
    }
}

func configureMainWindowChrome(_ window: NSWindow?, usesWorkspaceChrome: Bool) {
    window?.titleVisibility = .hidden
    window?.toolbarStyle = usesWorkspaceChrome ? .unified : .unifiedCompact
    window?.styleMask.remove(.fullSizeContentView)
    window?.titlebarAppearsTransparent = false
}
