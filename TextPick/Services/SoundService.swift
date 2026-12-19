import AppKit

/// Plays TextPick's short confirmation sound.
@MainActor
enum SoundService {
    private static let captureSound: NSSound? = {
        let sound = NSSound(named: "Pop")
        sound?.volume = 0.6
        return sound
    }()

    /// Plays after text is captured, unless the person turned off
    /// “Play user interface sound effects” in System Settings › Sound.
    static func playCaptureSound() {
        guard systemAllowsUISounds, let sound = captureSound else { return }
        sound.stop()
        sound.play()
    }

    private static var systemAllowsUISounds: Bool {
        (UserDefaults.standard.object(forKey: "com.apple.sound.uiaudio.enabled") as? Bool) ?? true
    }
}
