import os

/// Diagnostic logging. Never log recognized text or image contents here.
enum Log {
    private static let subsystem = "com.macloving.textpick"
    static let app = Logger(subsystem: subsystem, category: "app")
    static let capture = Logger(subsystem: subsystem, category: "capture")
    static let recognition = Logger(subsystem: subsystem, category: "recognition")
    static let hotKey = Logger(subsystem: subsystem, category: "hotkey")
}
