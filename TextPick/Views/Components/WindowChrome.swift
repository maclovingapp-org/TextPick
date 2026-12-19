import AppKit
import SwiftUI

/// Shared geometry for the Macloving window profile: a translucent window frame,
/// one opaque rounded container, a top bar of capsule controls, and an inset inspector.
enum Metrics {
    /// Space above the container that holds the traffic lights and lets the window be dragged.
    static let titlebarStrip: CGFloat = 28
    static let containerMargin: CGFloat = 12
    static let containerRadius: CGFloat = 12
    static let barControlHeight: CGFloat = 36
    static let barSpacing: CGFloat = 10
    static let inspectorWidth: CGFloat = 260
    static let inspectorRadius: CGFloat = 18
    /// One gutter between the editor and the inspector, and around the inspector's free edges.
    static let inspectorGutter: CGFloat = 12
    static let mainWindowMinSize = NSSize(width: 620, height: 420)
    static let mainWindowDefaultSize = NSSize(width: 780, height: 540)

    // Compact sidebar scale, shared by every navigation list (Settings categories).
    static let sidebarRowHeight: CGFloat = 28
    static let sidebarIconColumn: CGFloat = 18
    static let sidebarIconToLabel: CGFloat = 8
    static let sidebarRowRadius: CGFloat = 8
    static let sidebarInset: CGFloat = 12
}

/// Colour roles. Views use these instead of literals; everything follows the system appearance and accent.
enum Palette {
    static let container = Color(nsColor: .controlBackgroundColor)
    static let hover = Color(nsColor: .quaternaryLabelColor)
    static let inspectorFill = Color(nsColor: .quaternaryLabelColor).opacity(0.6)
    static let selection = Color(nsColor: .controlAccentColor)
}

/// The translucent surface behind the container's margins (and behind the Settings sidebar).
struct WindowMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// The bar drawn as the first thing inside the container.
struct TopBar<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Metrics.barSpacing) {
            leading
            Spacer(minLength: 8)
            GlassEffectContainer(spacing: Metrics.barSpacing) {
                HStack(spacing: Metrics.barSpacing) { trailing }
            }
        }
        .frame(minHeight: Metrics.barControlHeight)
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
    }
}

/// Related bar buttons grouped into one glass capsule.
struct BarGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 0) { content }
            .padding(.horizontal, 3)
            .frame(height: Metrics.barControlHeight)
            .glassEffect(.regular.interactive(), in: .capsule)
    }
}

/// A button inside a `BarGroup`: a capsule hover fill, no border of its own.
struct BarButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        BarButtonBody(configuration: configuration, isSelected: isSelected)
    }

    private struct BarButtonBody: View {
        let configuration: Configuration
        let isSelected: Bool
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.body.weight(.medium))
                .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                .padding(.horizontal, 10)
                .frame(minWidth: 30, minHeight: Metrics.barControlHeight - 6)
                .opacity(isEnabled ? 1 : 0.35)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
                .onHover { isHovered = $0 }
        }

        private var fill: Color {
            guard isEnabled else { return .clear }
            if configuration.isPressed { return Palette.hover.opacity(1.6) }
            return isHovered || isSelected ? Palette.hover : .clear
        }
    }
}

/// The Macloving inspector: one inset, rounded, flat panel. Its width is reserved by the parent layout.
struct InspectorPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(width: Metrics.inspectorWidth)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Palette.inspectorFill, in: RoundedRectangle(cornerRadius: Metrics.inspectorRadius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: Metrics.inspectorRadius, style: .continuous))
    }
}

/// Makes the hosting window's title bar transparent so content runs underneath the traffic lights.
/// Used by the Settings window, whose window SwiftUI creates.
struct TransparentTitleBar: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ConfiguringView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class ConfiguringView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configure()
        }

        override func layout() {
            super.layout()
            configure() // SwiftUI can reapply window settings after the first layout.
        }

        private func configure() {
            guard let window else { return }
            if !window.styleMask.contains(.fullSizeContentView) { window.styleMask.insert(.fullSizeContentView) }
            if !window.titlebarAppearsTransparent { window.titlebarAppearsTransparent = true }
            if window.titleVisibility != .hidden { window.titleVisibility = .hidden }
            if window.titlebarSeparatorStyle != .none { window.titlebarSeparatorStyle = .none }
        }
    }
}
