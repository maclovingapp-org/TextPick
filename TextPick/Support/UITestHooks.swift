#if DEBUG
import AppKit
import MaclovingOnboarding

/// Debug-only hooks for driving the interface during local UI verification.
/// None of this is compiled into Release builds.
///
/// - `-TPUITestAssumePermission`: behave as if Screen Recording were granted, so the
///   empty state and selection overlay can be inspected. The actual capture still goes
///   through ScreenCaptureKit, which macOS will refuse without the real permission.
/// - `-TPUITestAppearance light|dark`: force the app's appearance without changing the system.
/// - `-TPUITestPasteboardImage`: on launch, run the normal recognition pipeline on an
///   image placed on the private pasteboard named below, and present the review.
/// - `-TPUITestInspector`: with the pasteboard image, also show the captured-image inspector.
/// - `-TPUITestSettings general|copying|recognition|privacy`: open Settings on that page.
/// - `-TPUITestSettingsSearch <text>`: open Settings with that search already typed.
/// - `-TPOnboardingSnapshots`: write every onboarding page, light and dark, to `tmp/onboarding` in the app's
///   container for the owner's screenshot review, then quit.
enum UITestHooks {
    static let pasteboardName = NSPasteboard.Name("com.macloving.textpick.uitest")

    static var assumesPermission: Bool {
        ProcessInfo.processInfo.arguments.contains("-TPUITestAssumePermission")
    }

    private static func value(after flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static var settingsCategory: SettingsCategory {
        value(after: "-TPUITestSettings").flatMap(SettingsCategory.init(rawValue:)) ?? .general
    }

    /// MainView opens Settings at launch when this is set (SwiftUI's `openSettings` needs a view).
    static var opensSettings: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-TPUITestSettings") || arguments.contains("-TPUITestSettingsSearch")
    }

    static var settingsQuery: String { value(after: "-TPUITestSettingsSearch") ?? "" }

    static var writesOnboardingSnapshots: Bool {
        ProcessInfo.processInfo.arguments.contains("-TPOnboardingSnapshots")
    }

    @MainActor
    static func writeOnboardingSnapshots(with model: AppModel) {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("onboarding")
        DispatchQueue.main.async {
            do {
                let files = try MaclovingOnboarding.writeSnapshots(to: directory) { TextPickOnboarding.pages(model: model) }
                Log.app.info("Wrote \(files.count) onboarding snapshots to \(directory.path)")
            } catch {
                Log.app.error("Onboarding snapshots failed: \(error.localizedDescription)")
            }
            NSApp.terminate(nil)
        }
    }

    @MainActor
    static func runLaunchActions(with model: AppModel) {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-TPUITestAppearance"), index + 1 < arguments.count {
            NSApp.appearance = NSAppearance(named: arguments[index + 1] == "dark" ? .darkAqua : .aqua)
        }
        guard ProcessInfo.processInfo.arguments.contains("-TPUITestPasteboardImage") else { return }
        let pasteboard = NSPasteboard(name: pasteboardName)
        guard let image = NSImage(pasteboard: pasteboard)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            Log.app.error("UI test: no image on the test pasteboard")
            return
        }
        Task {
            await model.presentRecognition(ofTestImage: image)
            if arguments.contains("-TPUITestInspector") { model.isPreviewInspectorPresented = true }
        }
    }
}
#endif
