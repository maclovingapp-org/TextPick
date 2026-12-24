import AppKit
import Observation

/// What the main window is showing.
enum MainContent: Equatable {
    case welcome
    case empty
    case recognizing
    case review
    case noText
    case failure
}

/// The window that hosts the main interface, as seen by the model.
@MainActor
protocol MainWindowPresenting: AnyObject {
    var isVisible: Bool { get }
    func show()
    /// Hides the window for a capture and reports whether it was visible.
    func hideForCapture() -> Bool
    func close()
}

/// Application-wide state and the capture pipeline:
/// select → capture → recognize → review → copy.
@MainActor
@Observable
final class AppModel {
    let permission: ScreenCapturePermission
    let launchAtLogin: LaunchAtLoginService

    private(set) var flow = CaptureFlow()
    private(set) var review: ReviewSession?
    private(set) var noTextPreview: CapturePreview?
    private(set) var failure: CaptureError?
    private(set) var isShowingProgress = false
    private(set) var hotKey: HotKey
    private(set) var hotKeyProblem: HotKeyProblem?
    private(set) var showsCopiedConfirmation = false
    var isPreviewInspectorPresented = false

    @ObservationIgnored weak var windowPresenter: (any MainWindowPresenting)?
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let overlay = SelectionOverlayController()
    @ObservationIgnored private let captureService = ScreenCaptureService()
    @ObservationIgnored private let recognizer = TextRecognitionService()
    @ObservationIgnored private let clipboard: ClipboardService
    @ObservationIgnored private let hotKeys = GlobalHotKeyService()
    @ObservationIgnored private let copyHUD = CopyConfirmationHUD()
    @ObservationIgnored private var captureTask: Task<Void, Never>?
    @ObservationIgnored private var confirmationTask: Task<Void, Never>?
    @ObservationIgnored private var copiedResetTask: Task<Void, Never>?
    /// The app that was frontmost when the current capture started, and the display it used.
    @ObservationIgnored private var captureOrigin: (app: NSRunningApplication?, displayFrame: CGRect?) = (nil, nil)

    init(preferences: Preferences = Preferences(), clipboard: ClipboardService = ClipboardService()) {
        self.preferences = preferences
        self.clipboard = clipboard
        permission = ScreenCapturePermission(preferences: preferences)
        launchAtLogin = LaunchAtLoginService()
        hotKey = preferences.hotKey
    }

    // MARK: - Lifecycle

    func start() {
        hotKeys.onPress = { [weak self] in self?.startCapture() }
        hotKeyProblem = hotKeys.register(hotKey)
        if let hotKeyProblem {
            Log.hotKey.error("Global shortcut unavailable: \(String(describing: hotKeyProblem), privacy: .public)")
        }
        let recognizer = recognizer
        Task(priority: .utility) {
            await recognizer.prewarm()
        }
    }

    func shutdown() {
        captureTask?.cancel()
        overlay.cancel()
        overlay.dismiss()
        hotKeys.invalidate()
    }

    // MARK: - Derived state

    var content: MainContent {
        if isShowingProgress { return .recognizing }
        if failure != nil { return .failure }
        if review != nil { return .review }
        if noTextPreview != nil { return .noText }
        return permission.isGranted ? .empty : .welcome
    }

    var isCaptureInProgress: Bool { flow.isBusy }

    var canCopy: Bool {
        guard content == .review, let review else { return false }
        return !review.text.isEmpty
    }

    var hasResult: Bool { review != nil || noTextPreview != nil }

    // MARK: - Capture

    /// Starts a selection. Safe to call repeatedly: an overlay that is already up is left alone,
    /// and a capture or recognition that is still running is superseded.
    func startCapture() {
        permission.refresh()
        guard permission.isGranted else {
            // Never fail silently: surface the permission flow in the main window.
            if hasResult || permission.hasRequested { failure = .permissionDenied }
            showMainWindow()
            return
        }
        guard let generation = flow.begin() else { return }
        captureTask?.cancel()
        isShowingProgress = false
        captureTask = Task { [weak self] in
            await self?.runCapture(generation: generation)
        }
    }

    func cancelCapture() {
        switch flow.phase {
        case .idle:
            return
        case .selecting:
            overlay.cancel()
        case .capturing, .recognizing:
            captureTask?.cancel()
            flow.apply(.cancelled, generation: flow.generation)
            overlay.dismiss()
            isShowingProgress = false
        }
    }

    private func runCapture(generation: Int) async {
        let current = NSRunningApplication.current
        let previousApp = NSWorkspace.shared.frontmostApplication.flatMap { $0 == current ? nil : $0 }
        let windowWasVisible = windowPresenter?.hideForCapture() ?? false
        captureOrigin = (previousApp, nil)
        NSApp.activate()

        let outcome = await overlay.selectRegion()
        guard flow.generation == generation else {
            overlay.dismiss()
            return
        }

        switch outcome {
        case .cancelled:
            flow.apply(.selectionCancelled, generation: generation)
            restoreAfterCancellation(windowWasVisible: windowWasVisible, previousApp: previousApp)
        case .displayConfigurationChanged:
            flow.apply(.failed, generation: generation)
            present(.displayConfigurationChanged)
        case .selected(let region):
            flow.apply(.selectionFinished, generation: generation)
            captureOrigin.displayFrame = region.display.frame
            await process(region, generation: generation)
        }
    }

    private func process(_ region: CaptureRegion, generation: Int) async {
        let image: CGImage
        do {
            image = try await captureService.capture(region)
        } catch {
            // A newer capture may have its own overlay up by now; that one must stay, or its
            // selection could never finish and no further capture could start.
            guard flow.apply(.failed, generation: generation) else { return }
            overlay.dismiss()
            present(error as? CaptureError ?? .captureFailed(error.localizedDescription))
            return
        }
        guard flow.apply(.imageCaptured, generation: generation) else { return }
        overlay.dismiss()
        guard !Task.isCancelled else { return }
        await recognize(image, generation: generation)
    }

    /// Runs OCR on captured pixels and presents the result. The full-size image is
    /// released when this returns; only a reduced preview is kept for review.
    private func recognize(_ image: CGImage, generation: Int) async {
        // Only show progress when recognition is noticeably slow.
        let progressTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let self, self.flow.isCurrent(generation), self.flow.phase == .recognizing else { return }
            self.isShowingProgress = true
            self.windowPresenter?.show()
        }
        defer { progressTask.cancel() }

        do {
            let fragments = try await recognizer.recognize(image, options: recognitionOptions())
            let preview = await ImagePreparation.makePreview(of: image)
            guard !Task.isCancelled, flow.apply(.recognitionFinished, generation: generation) else { return }

            let document = LineAssembler().assemble(fragments)
            Log.recognition.info("Recognized \(document.lines.count) lines")
            progressTask.cancel()
            isShowingProgress = false
            failure = nil
            isPreviewInspectorPresented = false
            if document.isEmpty {
                review = nil
                noTextPreview = preview
            } else {
                noTextPreview = nil
                let autoCopyMode = preferences.autoCopyMode
                let session = ReviewSession(document: document, mode: autoCopyMode ?? preferences.defaultOutputMode, preview: preview)
                review = session
                if preferences.playsCaptureSound { SoundService.playCaptureSound() }
                if autoCopyMode != nil {
                    copyToClipboard(session.text)
                    if preferences.closesWindowAfterCopy {
                        // Quick flow: confirm with a brief HUD and go straight back to the previous app.
                        windowPresenter?.close()
                        copyHUD.show(detail: session.statistics.summary, onScreenWithFrame: captureOrigin.displayFrame)
                        returnFocusToPreviousApp()
                        return
                    }
                }
            }
            windowPresenter?.show()
        } catch is CancellationError {
            if flow.apply(.cancelled, generation: generation) { isShowingProgress = false }
        } catch {
            guard flow.apply(.failed, generation: generation) else { return }
            present(error as? CaptureError ?? .recognitionFailed(error.localizedDescription))
        }
    }

    #if DEBUG
    /// Sends an image through the same recognition path a screen capture takes.
    func presentRecognition(ofTestImage image: CGImage) async {
        guard let generation = flow.begin() else { return }
        flow.apply(.selectionFinished, generation: generation)
        flow.apply(.imageCaptured, generation: generation)
        await recognize(image, generation: generation)
    }
    #endif

    private func recognitionOptions() -> TextRecognitionService.Options {
        TextRecognitionService.Options(
            detectsLanguageAutomatically: preferences.detectsLanguageAutomatically,
            languages: preferences.detectsLanguageAutomatically
                ? []
                : preferences.preferredLanguageIdentifiers.map { Locale.Language(identifier: $0) }
        )
    }

    private func present(_ error: CaptureError) {
        isShowingProgress = false
        failure = error
        showMainWindow()
    }

    private func restoreAfterCancellation(windowWasVisible: Bool, previousApp: NSRunningApplication?) {
        if windowWasVisible {
            windowPresenter?.show()
        } else if let previousApp, !previousApp.isTerminated {
            // Hand focus back to where the person was working.
            NSApp.yieldActivation(to: previousApp)
            previousApp.activate(from: .current, options: [])
        }
    }

    // MARK: - Review

    func setOutputMode(_ mode: OutputMode) {
        review?.mode = mode
    }

    func revertEdits() {
        review?.revertEdits()
    }

    func copyResult() {
        guard canCopy, let review else { return }
        copyToClipboard(review.text)
        guard preferences.closesWindowAfterCopy else { return }
        confirmationTask?.cancel()
        confirmationTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.windowPresenter?.close()
            self?.returnFocusToPreviousApp()
        }
    }

    /// Writes text to the clipboard and shows the in-window "Copied" confirmation.
    private func copyToClipboard(_ text: String) {
        clipboard.copy(text)
        showsCopiedConfirmation = true
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [.announcement: "Copied to clipboard", .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )
        copiedResetTask?.cancel()
        copiedResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            self?.showsCopiedConfirmation = false
        }
    }

    /// Returns focus to the app that was frontmost before the capture. Deactivating (rather
    /// than hiding) keeps the copy confirmation HUD on screen.
    private func returnFocusToPreviousApp() {
        if let app = captureOrigin.app, !app.isTerminated {
            NSApp.yieldActivation(to: app)
            app.activate(from: .current, options: [])
        } else {
            NSApp.deactivate()
        }
    }

    func dismissFailure() {
        failure = nil
    }

    // MARK: - Window and permission

    func showMainWindow() {
        windowPresenter?.show()
    }

    func requestPermission() {
        permission.request()
    }

    func relaunchApp() {
        permission.relaunch { [weak self] in
            self?.hotKeys.invalidate()
        }
    }

    // MARK: - Shortcut

    /// Tries a new global shortcut. On failure the previous shortcut stays active.
    func updateHotKey(_ newValue: HotKey) -> HotKeyProblem? {
        if let problem = hotKeys.register(newValue) { return problem }
        hotKey = newValue
        hotKeyProblem = nil
        preferences.hotKey = newValue
        return nil
    }

    func suspendHotKey() {
        hotKeys.suspend()
    }

    func resumeHotKey() {
        hotKeys.resume()
    }

    // MARK: - Editor text size

    func adjustEditorFontSize(by delta: Double) {
        preferences.editorFontSize += delta
    }

    func resetEditorFontSize() {
        preferences.editorFontSize = Preferences.defaultEditorFontSize
    }
}

extension ImagePreparation {
    /// Builds the in-memory preview away from the main actor.
    @concurrent
    static func makePreview(of image: CGImage) async -> CapturePreview {
        CapturePreview(image: thumbnail(of: image), pixelSize: CGSize(width: image.width, height: image.height))
    }
}
