import AppKit
import MaclovingOnboarding

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var windowController: MainWindowController?
    private var activationObserver: NSObjectProtocol?

    /// Unit tests load the app as a host; they must not register shortcuts or open windows.
    static var isHostingTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !Self.isHostingTests else { return }

        let controller = MainWindowController(model: model)
        windowController = controller
        model.windowPresenter = controller
        model.start()
        controller.show()
        #if DEBUG
        UITestHooks.runLaunchActions(with: model)
        if UITestHooks.writesOnboardingSnapshots {
            UITestHooks.writeOnboardingSnapshots(with: model)
            return
        }
        #endif
        // First run: the shared Macloving onboarding, once. Help › Welcome to TextPick reopens it.
        MaclovingOnboarding.showIfNeeded { TextPickOnboarding.pages(model: model) }

        // Permission can change in System Settings while the app is running.
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.model.permission.refresh()
                self?.model.launchAtLogin.refresh()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { model.showMainWindow() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
        }
        model.shutdown()
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }
}
