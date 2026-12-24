import AppKit

/// Presents one selection overlay per display and reports the chosen region.
///
/// Guarantees:
/// - Only one selection can be in progress.
/// - Every exit path (selection, Escape, display change, deactivation) resumes the caller exactly once.
/// - Panels and observers are always removed by `dismiss()`.
@MainActor
final class SelectionOverlayController {
    enum Outcome: Equatable, Sendable {
        case selected(CaptureRegion)
        case cancelled
        case displayConfigurationChanged
    }

    private struct Session {
        let panel: SelectionOverlayPanel
        let view: SelectionOverlayView
        let display: DisplayInfo
    }

    private var sessions: [Session] = []
    private var continuation: CheckedContinuation<Outcome, Never>?
    private var observers: [NSObjectProtocol] = []

    var isPresented: Bool { !sessions.isEmpty }
    var isSelecting: Bool { continuation != nil }

    /// Shows the overlay and waits for a selection. After `.selected`, the overlay stays
    /// visible (and excluded from capture) until the caller calls `dismiss()`.
    func selectRegion() async -> Outcome {
        guard continuation == nil else { return .cancelled }
        // The overlay of a capture that this one replaces can still be up.
        dismiss()
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            present()
        }
    }

    /// Ends an in-progress selection as cancelled.
    func cancel() {
        finish(.cancelled)
    }

    func dismiss() {
        removeObservers()
        let panels = sessions.map(\.panel)
        sessions.removeAll()
        guard !panels.isEmpty else { return }

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panels.forEach(Self.close)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            for panel in panels { panel.animator().alphaValue = 0 }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(140))
            panels.forEach(Self.close)
        }
    }

    // MARK: - Presentation

    private func present() {
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            finish(.displayConfigurationChanged)
            return
        }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        for screen in screens {
            guard let displayID = screen.displayID else { continue }
            let display = DisplayInfo(id: displayID, frame: screen.frame, scale: screen.backingScaleFactor)
            let panel = SelectionOverlayPanel(frame: screen.frame)
            let view = SelectionOverlayView(
                frame: CGRect(origin: .zero, size: screen.frame.size),
                topInset: screen.topObstructionHeight
            )

            view.onSelection = { [weak self] rect in
                self?.complete(with: rect, on: display)
            }
            view.onCaptureEntireDisplay = { [weak self] in
                self?.complete(with: CGRect(origin: .zero, size: display.frame.size), on: display)
            }
            view.onCancel = { [weak self] in
                self?.finish(.cancelled)
            }
            view.onDragStarted = { [weak self] in
                self?.sessions.forEach { $0.view.setHintVisible(false, animated: true) }
            }

            panel.contentView = view
            panel.alphaValue = reduceMotion ? 1 : 0
            panel.orderFrontRegardless()
            sessions.append(Session(panel: panel, view: view, display: display))
        }

        guard !sessions.isEmpty else {
            finish(.displayConfigurationChanged)
            return
        }

        // Keyboard focus goes to the display under the pointer so Escape works immediately.
        let pointer = NSEvent.mouseLocation
        let displays = sessions.map(\.display)
        let target = CaptureGeometry.display(containing: pointer, in: displays)
        let keySession = sessions.first { $0.display.id == target?.id } ?? sessions[0]
        keySession.panel.makeKey()
        keySession.panel.makeFirstResponder(keySession.view)
        NSCursor.crosshair.set()

        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                for session in sessions { session.panel.animator().alphaValue = 1 }
            }
        }

        installObservers()
        NSAccessibility.post(
            element: keySession.view,
            notification: .announcementRequested,
            userInfo: [
                .announcement: "Select an area to capture text. Press Return to capture the whole screen, or Escape to cancel.",
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }

    private func complete(with rect: CGRect, on display: DisplayInfo) {
        guard continuation != nil else { return }
        sessions.forEach { $0.view.lock() }
        finish(.selected(CaptureRegion(display: display, selection: rect)), dismissing: false)
    }

    private func finish(_ outcome: Outcome, dismissing: Bool = true) {
        guard let continuation else { return }
        self.continuation = nil
        removeObservers()
        if dismissing { dismiss() }
        continuation.resume(returning: outcome)
    }

    // MARK: - Observers

    private func installObservers() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish(.displayConfigurationChanged) }
        })
        observers.append(center.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish(.cancelled) }
        })
    }

    private func removeObservers() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    private static func close(_ panel: SelectionOverlayPanel) {
        panel.orderOut(nil)
        panel.close()
    }
}
