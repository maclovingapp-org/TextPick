import AppKit
import QuartzCore

/// Draws the scrim, the selection rectangle, and its size badge, and turns
/// mouse and keyboard input into a selection.
///
/// Everything is drawn with plain, solid-colored layers (no rasterized paths),
/// with implicit animations disabled, so the rectangle tracks the pointer
/// without lag even on large Retina displays.
final class SelectionOverlayView: NSView {
    var onSelection: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?
    var onCaptureEntireDisplay: (() -> Void)?
    var onDragStarted: (() -> Void)?

    /// Four bands around the selection form the scrim, leaving the selection undimmed.
    private let scrimLayers = (0..<4).map { _ in CALayer() }
    private let outerBorderLayer = CALayer()
    private let innerBorderLayer = CALayer()
    private let badgeLayer = CALayer()
    private let badgeTextLayer = CATextLayer()
    private let hintView: OverlayHintView

    private var dragOrigin: CGPoint?
    private var didStartDrag = false
    private var isLocked = false
    private(set) var selection: CGRect = .zero
    private var trackingArea: NSTrackingArea?

    private let increaseContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    private let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency

    init(frame: CGRect, topInset: CGFloat) {
        hintView = OverlayHintView()
        super.init(frame: frame)
        // AppKit creates the backing layer lazily through `makeBackingLayer()`.
        wantsLayer = true
        layerContentsRedrawPolicy = .never

        addSubview(hintView)
        hintView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hintView.centerXAnchor.constraint(equalTo: centerXAnchor),
            hintView.topAnchor.constraint(equalTo: topAnchor, constant: topInset + 28)
        ])

        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Screen text selection")
        setAccessibilityHelp("Drag across the text to capture. Press Return to capture the whole screen, or Escape to cancel.")
        render()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: - Layers

    override func makeBackingLayer() -> CALayer {
        let layer = CALayer()
        configureLayers(in: layer)
        return layer
    }

    override func layout() {
        super.layout()
        render()
    }

    private func configureLayers(in layer: CALayer) {
        let scrimOpacity: CGFloat = increaseContrast || reduceTransparency ? 0.45 : 0.3
        for band in scrimLayers {
            band.backgroundColor = NSColor.black.withAlphaComponent(scrimOpacity).cgColor
        }

        outerBorderLayer.borderColor = NSColor.black.withAlphaComponent(increaseContrast ? 0.9 : 0.55).cgColor
        outerBorderLayer.borderWidth = borderWidth
        innerBorderLayer.borderColor = NSColor.white.cgColor
        innerBorderLayer.borderWidth = borderWidth

        badgeLayer.backgroundColor = NSColor.black.withAlphaComponent(increaseContrast ? 0.92 : 0.72).cgColor
        badgeLayer.cornerRadius = 5
        badgeLayer.cornerCurve = .continuous
        if increaseContrast {
            badgeLayer.borderColor = NSColor.white.cgColor
            badgeLayer.borderWidth = 1
        }
        badgeTextLayer.alignmentMode = .center
        badgeTextLayer.truncationMode = .none
        badgeLayer.addSublayer(badgeTextLayer)

        // Negative z positions keep these beneath the hint subview's layer.
        for (index, sublayer) in (scrimLayers + [outerBorderLayer, innerBorderLayer, badgeLayer]).enumerated() {
            sublayer.zPosition = CGFloat(index - 8)
            sublayer.actions = ["position": NSNull(), "bounds": NSNull(), "frame": NSNull(), "hidden": NSNull(), "contents": NSNull()]
            layer.addSublayer(sublayer)
        }
        badgeTextLayer.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull(), "string": NSNull()]
        updateContentsScale()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateContentsScale()
    }

    private func updateContentsScale() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        for sublayer in scrimLayers + [outerBorderLayer, innerBorderLayer, badgeLayer, badgeTextLayer] {
            sublayer.contentsScale = scale
        }
    }

    private var borderWidth: CGFloat { increaseContrast ? 2 : 1 }

    private func render() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let hasSelection = selection.width > 0 && selection.height > 0
        let hole = hasSelection ? selection : CGRect(x: bounds.minX, y: bounds.maxY, width: 0, height: 0)
        // Bottom, top, left, and right bands around the undimmed selection.
        scrimLayers[0].frame = CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: hole.minY - bounds.minY)
        scrimLayers[1].frame = CGRect(x: bounds.minX, y: hole.maxY, width: bounds.width, height: bounds.maxY - hole.maxY)
        scrimLayers[2].frame = CGRect(x: bounds.minX, y: hole.minY, width: hole.minX - bounds.minX, height: hole.height)
        scrimLayers[3].frame = CGRect(x: hole.maxX, y: hole.minY, width: bounds.maxX - hole.maxX, height: hole.height)

        outerBorderLayer.isHidden = !hasSelection
        innerBorderLayer.isHidden = !hasSelection
        badgeLayer.isHidden = !CaptureGeometry.isMeaningfulSelection(selection)
        guard hasSelection else { return }

        // Borders sit just outside the selection so they never cover the text being captured.
        innerBorderLayer.frame = selection.insetBy(dx: -borderWidth, dy: -borderWidth)
        outerBorderLayer.frame = selection.insetBy(dx: -borderWidth * 2, dy: -borderWidth * 2)

        if !badgeLayer.isHidden { layoutBadge() }
    }

    private func layoutBadge() {
        let text = "\(Int(selection.width.rounded())) × \(Int(selection.height.rounded()))"
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white])
        badgeTextLayer.string = attributed

        let textSize = attributed.size()
        let badgeSize = CGSize(width: ceil(textSize.width) + 12, height: ceil(textSize.height) + 6)
        var origin = CGPoint(x: selection.maxX - badgeSize.width, y: selection.minY - badgeSize.height - 6)
        if origin.y < 4 { origin.y = selection.minY + 6 }
        origin.x = min(max(origin.x, 4), bounds.maxX - badgeSize.width - 4)

        badgeLayer.frame = CGRect(origin: origin, size: badgeSize)
        badgeTextLayer.frame = CGRect(x: 0, y: (badgeSize.height - ceil(textSize.height)) / 2, width: badgeSize.width, height: ceil(textSize.height))
    }

    // MARK: - Hint

    func setHintVisible(_ visible: Bool, animated: Bool) {
        hintView.setVisible(visible, animated: animated)
    }

    func emphasizeHint() {
        hintView.emphasize()
    }

    /// Stops accepting input once a selection has been handed off.
    func lock() {
        isLocked = true
        dragOrigin = nil
        setHintVisible(false, animated: false)
    }

    // MARK: - Cursor

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect, .mouseEnteredAndExited],
            owner: self
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func cursorUpdate(with event: NSEvent) {
        NSCursor.crosshair.set()
    }

    override func mouseEntered(with event: NSEvent) {
        NSCursor.crosshair.set()
    }

    override func mouseMoved(with event: NSEvent) {
        NSCursor.crosshair.set()
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        guard !isLocked else { return }
        window?.makeKey()
        let point = CaptureGeometry.clamp(convert(event.locationInWindow, from: nil), to: bounds)
        dragOrigin = point
        didStartDrag = false
        selection = .zero
        render()
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isLocked, let dragOrigin else { return }
        // Points outside this display are clamped, so the selection stays on the display where it began.
        let point = CaptureGeometry.clamp(convert(event.locationInWindow, from: nil), to: bounds)
        selection = backingAligned(CaptureGeometry.rect(from: dragOrigin, to: point))
        if !didStartDrag && CaptureGeometry.isMeaningfulSelection(selection) {
            didStartDrag = true
            onDragStarted?()
        }
        render()
    }

    override func mouseUp(with event: NSEvent) {
        guard !isLocked, dragOrigin != nil else { return }
        dragOrigin = nil
        if CaptureGeometry.isMeaningfulSelection(selection) {
            lock()
            onSelection?(selection)
        } else {
            selection = .zero
            render()
            emphasizeHint()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard !isLocked else { return }
        onCancel?()
    }

    // MARK: - Keyboard

    override func keyDown(with event: NSEvent) {
        guard !isLocked else { return }
        switch Int(event.keyCode) {
        case 53: // Escape
            onCancel?()
        case 36, 76: // Return, Enter
            lock()
            onCaptureEntireDisplay?()
        default:
            break
        }
    }

    override func cancelOperation(_ sender: Any?) {
        guard !isLocked else { return }
        onCancel?()
    }

    private func backingAligned(_ rect: CGRect) -> CGRect {
        guard rect.width > 0, rect.height > 0 else { return rect }
        return CaptureGeometry.clamp(backingAlignedRect(rect, options: .alignAllEdgesNearest), to: bounds)
    }
}

/// The instruction capsule shown at the top of each display.
final class OverlayHintView: NSView {
    private let glassView = NSGlassEffectView()
    private let titleLabel = NSTextField(labelWithString: "Drag across the text you want to capture")
    private let detailLabel = NSTextField(labelWithString: "Esc to cancel  ·  Return captures the whole screen")
    private let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

    init() {
        super.init(frame: .zero)
        wantsLayer = true

        titleLabel.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        titleLabel.textColor = .labelColor
        detailLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        detailLabel.textColor = .secondaryLabelColor
        for label in [titleLabel, detailLabel] {
            label.alignment = .center
            label.lineBreakMode = .byTruncatingTail
        }

        let stack = NSStackView(views: [titleLabel, detailLabel])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 11),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -11)
        ])

        glassView.contentView = content
        glassView.cornerRadius = 24
        // A light tint keeps the text legible over busy content.
        glassView.tintColor = NSColor.windowBackgroundColor.withAlphaComponent(0.45)
        glassView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glassView)
        NSLayoutConstraint.activate([
            glassView.leadingAnchor.constraint(equalTo: leadingAnchor),
            glassView.trailingAnchor.constraint(equalTo: trailingAnchor),
            glassView.topAnchor.constraint(equalTo: topAnchor),
            glassView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // Let clicks on the hint start a selection underneath it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func setVisible(_ visible: Bool, animated: Bool) {
        let target: CGFloat = visible ? 1 : 0
        guard alphaValue != target else { return }
        if animated && !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                animator().alphaValue = target
            }
        } else {
            alphaValue = target
        }
    }

    /// A brief reminder after a click that didn't select anything.
    func emphasize() {
        titleLabel.stringValue = "Drag to select an area"
        setVisible(true, animated: true)
        NSAccessibility.post(
            element: self,
            notification: .announcementRequested,
            userInfo: [.announcement: "Drag to select an area", .priority: NSAccessibilityPriorityLevel.medium.rawValue]
        )
        guard !reduceMotion, let layer else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.55
        pulse.toValue = 1
        pulse.duration = 0.25
        layer.add(pulse, forKey: "pulse")
    }
}
