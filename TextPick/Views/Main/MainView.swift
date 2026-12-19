import SwiftUI

/// Root of the main window: a translucent frame around one opaque rounded container.
/// The container holds the top bar and the current state, with a short cross-fade between states.
struct MainView: View {
    @Bindable var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if DEBUG
    @Environment(\.openSettings) private var openSettings
    #endif

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.containerRadius, style: .continuous)
        VStack(spacing: 0) {
            MainTopBar(model: model)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: model.content)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.container, in: shape)
        .clipShape(shape)
        .shadow(color: .black.opacity(0.02), radius: 5, y: 1)
        .padding(.top, Metrics.titlebarStrip)
        .padding([.horizontal, .bottom], Metrics.containerMargin)
        .frame(minWidth: Metrics.mainWindowMinSize.width, maxWidth: .infinity,
               minHeight: Metrics.mainWindowMinSize.height, maxHeight: .infinity)
        .ignoresSafeArea()
        .background { WindowMaterial().ignoresSafeArea() }
        #if DEBUG
        .task {
            guard UITestHooks.opensSettings else { return }
            try? await Task.sleep(for: .milliseconds(400))
            openSettings()
        }
        #endif
    }

    @ViewBuilder
    private var content: some View {
        switch model.content {
        case .welcome:
            WelcomeView(model: model, permission: model.permission)
                .transition(.opacity)
        case .empty:
            EmptyStateView(model: model)
                .transition(.opacity)
        case .recognizing:
            RecognizingView(onCancel: model.cancelCapture)
                .transition(.opacity)
        case .review:
            if let review = model.review {
                ReviewLayout(model: model, session: review)
                    .id(ObjectIdentifier(review))
                    .transition(.opacity)
            }
        case .noText:
            NoTextView(model: model)
                .transition(.opacity)
        case .failure:
            if let failure = model.failure {
                FailureView(error: failure, model: model)
                    .transition(.opacity)
            }
        }
    }
}

/// The editor plus, when shown, the captured-image inspector. The inspector's width is reserved
/// here so it never covers the text.
private struct ReviewLayout: View {
    @Bindable var model: AppModel
    let session: ReviewSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let showsInspector = model.isPreviewInspectorPresented
        HStack(spacing: showsInspector ? Metrics.inspectorGutter : 0) {
            ReviewView(session: session)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if showsInspector {
                InspectorPanel {
                    CapturePreviewInspector(preview: session.preview)
                }
                .padding(.bottom, Metrics.inspectorGutter)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.trailing, showsInspector ? Metrics.inspectorGutter : 0)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: showsInspector)
    }
}

/// The bar at the top of the container: the window's title and state on the leading side,
/// the review actions on the trailing side.
private struct MainTopBar: View {
    @Bindable var model: AppModel

    var body: some View {
        TopBar {
            VStack(alignment: .leading, spacing: 1) {
                Text("TextPick")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .fixedSize()
        } trailing: {
            if model.content == .review, let review = model.review {
                ReviewActions(model: model, session: review)
            }
        }
    }

    private var subtitle: String {
        switch model.content {
        case .welcome: "Set up screen access"
        case .empty: "Ready to capture"
        case .recognizing: "Recognizing text"
        case .review:
            if let review = model.review {
                "Captured \(review.capturedAt.formatted(.dateTime.hour().minute()))"
            } else {
                "Review"
            }
        case .noText: "No text found"
        case .failure: "Something went wrong"
        }
    }
}

/// Format switch, capture and image buttons, and the one prominent action: Copy Text.
/// Labels give way to icons only when the window is too narrow for them.
private struct ReviewActions: View {
    @Bindable var model: AppModel
    @Bindable var session: ReviewSession

    var body: some View {
        OutputModePicker(session: session)

        ViewThatFits(in: .horizontal) {
            toolGroup(showsLabels: true)
            toolGroup(showsLabels: false)
        }

        CopyButton(model: model)
    }

    private func toolGroup(showsLabels: Bool) -> some View {
        BarGroup {
            Button {
                model.startCapture()
            } label: {
                if showsLabels {
                    Label("Capture Again", systemImage: "text.viewfinder")
                } else {
                    Image(systemName: "text.viewfinder")
                }
            }
            .buttonStyle(BarButtonStyle())
            .help("Select another area of the screen (⌘N)")
            .accessibilityLabel("Capture Again")

            Button {
                model.isPreviewInspectorPresented.toggle()
            } label: {
                Image(systemName: "sidebar.trailing")
            }
            .buttonStyle(BarButtonStyle(isSelected: model.isPreviewInspectorPresented))
            .help(model.isPreviewInspectorPresented ? "Hide the captured image (⌥⌘I)" : "Show the captured image (⌥⌘I)")
            .accessibilityLabel("Captured Image")
            .accessibilityValue(model.isPreviewInspectorPresented ? "Shown" : "Hidden")
        }
        .fixedSize()
    }
}

/// The Lines / Paragraphs switch.
struct OutputModePicker: View {
    @Bindable var session: ReviewSession

    var body: some View {
        Picker("Text Format", selection: $session.mode) {
            ForEach(OutputMode.allCases) { mode in
                Text(mode.shortTitle)
                    .accessibilityLabel(mode.title)
                    .help(mode.explanation)
                    .tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.extraLarge)
        .fixedSize()
        .help("Choose how line breaks are handled (⌘1, ⌘2)")
    }
}

/// The primary action. Shows a brief "Copied" confirmation instead of a dialog.
struct CopyButton: View {
    let model: AppModel

    var body: some View {
        Button {
            model.copyResult()
        } label: {
            Label(
                model.showsCopiedConfirmation ? "Copied" : "Copy Text",
                systemImage: model.showsCopiedConfirmation ? "checkmark" : "doc.on.doc"
            )
            .contentTransition(.symbolEffect(.replace))
            .labelStyle(.titleAndIcon)
            .frame(minWidth: 92)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.extraLarge)
        .disabled(!model.canCopy)
        .help("Copy the text to the clipboard (⇧⌘C)")
        .accessibilityHint("Copies the edited text to the clipboard.")
    }
}
