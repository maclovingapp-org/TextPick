import AppKit
import SwiftUI

/// Owns the single main window. AppKit ownership lets the capture flow hide
/// the window during selection and bring it back reliably afterwards,
/// including after the person has closed it.
@MainActor
final class MainWindowController: NSWindowController, NSWindowDelegate, MainWindowPresenting {
    init(model: AppModel) {
        let hostingController = NSHostingController(rootView: MainView(model: model))
        hostingController.sizingOptions = [.minSize]
        // The bar is drawn inside the content container, so no system toolbar or title is bridged.
        hostingController.sceneBridgingOptions = []

        let window = NSWindow(contentViewController: hostingController)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.title = "TextPick"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.tabbingMode = .disallowed
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.identifier = NSUserInterfaceItemIdentifier("main")
        window.setContentSize(Metrics.mainWindowDefaultSize)
        window.contentMinSize = Metrics.mainWindowMinSize
        window.center()
        // New key: frames saved for the old, narrower layout would fall below the new minimum.
        window.setFrameAutosaveName("MainWindow.v2")

        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    var isVisible: Bool {
        guard let window else { return false }
        return window.isVisible && !window.isMiniaturized
    }

    func show() {
        guard let window else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func hideForCapture() -> Bool {
        let wasVisible = isVisible
        window?.orderOut(nil)
        return wasVisible
    }

    override func close() {
        window?.orderOut(nil)
    }
}
