import SwiftUI

/// Inspector content with the captured image, for checking the result against the source.
/// Drawn inside the shared `InspectorPanel`.
struct CapturePreviewInspector: View {
    let preview: CapturePreview?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Captured Area")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                if let preview {
                    CapturedImageView(preview: preview)
                    Text("\(Int(preview.pixelSize.width)) × \(Int(preview.pixelSize.height)) pixels")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Label("Held in memory only, and discarded with this result.", systemImage: "lock")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("No image")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// The captured pixels, scaled to fit, framed with a hairline.
struct CapturedImageView: View {
    let preview: CapturePreview

    var body: some View {
        Image(decorative: preview.image, scale: 1)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.separator, lineWidth: 1)
            }
            .accessibilityElement()
            .accessibilityLabel("Image of the captured area")
            .accessibilityAddTraits(.isImage)
    }
}
