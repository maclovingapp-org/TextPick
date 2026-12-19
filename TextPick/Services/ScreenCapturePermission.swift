import AppKit
import CoreGraphics
import Observation

/// Tracks the Screen Recording (screen capture) permission as macOS reports it.
///
/// The app never assumes permission: `isGranted` only becomes true when
/// `CGPreflightScreenCaptureAccess()` says so.
@MainActor
@Observable
final class ScreenCapturePermission {
    private(set) var isGranted: Bool
    private(set) var hasRequested: Bool

    @ObservationIgnored private let preferences: Preferences

    init(preferences: Preferences = Preferences()) {
        self.preferences = preferences
        isGranted = Self.preflight()
        hasRequested = preferences.didRequestScreenCapture
    }

    private static func preflight() -> Bool {
        #if DEBUG
        if UITestHooks.assumesPermission { return true }
        #endif
        return CGPreflightScreenCaptureAccess()
    }

    func refresh() {
        let granted = Self.preflight()
        if granted != isGranted { isGranted = granted }
    }

    /// Shows the system prompt the first time; afterwards macOS only allows changes in System Settings.
    func request() {
        preferences.didRequestScreenCapture = true
        hasRequested = true
        if !CGRequestScreenCaptureAccess() {
            refresh()
        } else {
            isGranted = true
        }
    }

    /// Polls while the permission screen is visible. Cancelled automatically with the calling task.
    func monitorUntilGranted() async {
        while !Task.isCancelled && !isGranted {
            try? await Task.sleep(for: .seconds(1))
            refresh()
        }
    }

    func openSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ScreenCapture",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        ]
        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) { return }
        }
    }

    /// Some macOS versions apply a new grant only after the app restarts.
    func relaunch(beforeTerminating prepare: @MainActor () -> Void) {
        prepare()
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            Task { @MainActor in
                if let error {
                    Log.app.error("Relaunch failed: \(error.localizedDescription, privacy: .public)")
                }
                NSApp.terminate(nil)
            }
        }
    }
}
