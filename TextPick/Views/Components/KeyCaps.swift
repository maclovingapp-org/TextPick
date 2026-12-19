import SwiftUI

/// A shortcut drawn as individual key caps, e.g. ⌘ ⇧ 2.
struct KeyCaps: View {
    let hotKey: HotKey
    var font: Font = .body

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(hotKey.keyCapLabels.enumerated()), id: \.offset) { _, label in
                KeyCap(label: label, font: font)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hotKey.accessibilityLabel)
    }
}

struct KeyCap: View {
    let label: String
    var font: Font = .body
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Text(label)
            .font(font.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .frame(minWidth: 22, minHeight: 22)
            .padding(.horizontal, 5)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(contrast == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(.separator), lineWidth: 1)
            }
    }
}

/// The app's capture glyph: a viewfinder framing lines of text.
struct CaptureGlyph: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Image(systemName: "viewfinder")
                .font(.system(size: size, weight: .ultraLight))
                .foregroundStyle(.tertiary)
            Image(systemName: "text.alignleft")
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.tint)
        }
        .accessibilityHidden(true)
    }
}

/// "Processed on this Mac" note used on first-run surfaces.
struct PrivacyNote: View {
    var body: some View {
        Label("Text is recognized on this Mac. Captures are never saved or uploaded.", systemImage: "lock")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
    }
}
