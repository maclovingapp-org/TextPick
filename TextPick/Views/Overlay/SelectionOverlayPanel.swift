import AppKit

/// A borderless, transparent panel that covers one display during selection.
final class SelectionOverlayPanel: NSPanel {
    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(frame, display: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // Set last: NSPanel's floating-panel setup would otherwise lower the level.
        // Screen-saver level covers the menu bar and Dock.
        level = .screenSaver
        setAccessibilityLabel("Text capture overlay")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

extension NSScreen {
    /// The CoreGraphics display identifier for this screen.
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    /// Height reserved at the top for the menu bar and camera housing.
    var topObstructionHeight: CGFloat {
        max(frame.maxY - visibleFrame.maxY, safeAreaInsets.top)
    }
}
