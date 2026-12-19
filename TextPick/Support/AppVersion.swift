import Foundation

/// The version shown in Settings, e.g. "Version 1.0.3". Never shows the build number.
enum AppVersion {
    static var marketing: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    static var display: String { "Version \(marketing)" }
}
