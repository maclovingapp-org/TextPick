import AppKit

/// A brief, non-interactive "Copied" confirmation shown when text is copied
/// automatically without opening the review window.
@MainActor
final class CopyConfirmationHUD {
    private var panel: NSPanel?
    private var dismissTask: Task<Void, Never>?

    /// Shows the HUD near the top of the given screen (or the main screen) and fades it out.
    func show(detail: String, onScreenWithFrame screenFrame: CGRect?) {
        dismissTask?.cancel()
        panel?.orderOut(nil)

        let screen = NSScreen.screens.first { $0.frame == screenFrame } ?? NSScreen.main
        guard let screen else { return }

        let content = HUDContentView(title: "Copied to Clipboard", detail: detail)
        let size = content.preferredSize
        content.frame = CGRect(origin: .zero, size: size)
        let visible = screen.visibleFrame
        let frame = CGRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.maxY - size.height - 28).rounded(),
            width: size.width,
            height: size.height
        )

        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.level = .statusBar
        panel.contentView = content
        self.panel = panel

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.alphaValue = reduceMotion ? 1 : 0
        panel.orderFrontRegardless()
        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                panel.animator().alphaValue = 1
            }
        }

        NSAccessibility.post(
            element: content,
            notification: .announcementRequested,
            userInfo: [.announcement: "Copied to clipboard. \(detail)", .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )

        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            if !reduceMotion {
                await NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.25
                    panel.animator().alphaValue = 0
                }
            }
            guard !Task.isCancelled else { return }
            panel.orderOut(nil)
            if self?.panel === panel { self?.panel = nil }
        }
    }
}

/// Glass capsule with a checkmark, a title, and a short detail line.
private final class HUDContentView: NSView {
    /// Measured from the content itself; the glass view does not report a fitting size.
    private(set) var preferredSize: CGSize = .zero

    init(title: String, detail: String) {
        super.init(frame: .zero)

        let symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white, .systemGreen]))
        let icon = NSImageView(image: NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(symbolConfiguration) ?? NSImage())
        icon.setAccessibilityElement(false)

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        titleLabel.textColor = .labelColor
        let detailLabel = NSTextField(labelWithString: detail)
        detailLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        detailLabel.textColor = .secondaryLabelColor

        let labels = NSStackView(views: [titleLabel, detailLabel])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 1

        let row = NSStackView(views: [icon, labels])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            row.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10)
        ])
        let measured = container.fittingSize
        preferredSize = CGSize(width: ceil(max(measured.width, 200)), height: ceil(max(measured.height, 48)))

        let glass = NSGlassEffectView()
        glass.contentView = container
        glass.cornerRadius = 24
        glass.tintColor = NSColor.windowBackgroundColor.withAlphaComponent(0.45)
        glass.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glass)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: trailingAnchor),
            glass.topAnchor.constraint(equalTo: topAnchor),
            glass.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel("\(title). \(detail)")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
