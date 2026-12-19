import MaclovingOnboarding
import SwiftUI

/// TextPick's first-run pages for the shared Macloving onboarding template. The template draws the window,
/// the real icon, the keyboard handling (Return, Esc, ⌘[), VoiceOver, and the once-only record.
enum TextPickOnboarding {
    @MainActor
    @OnboardingBuilder
    static func pages(model: AppModel) -> [OnboardingPage] {
        OnboardingPage.welcome(
            title: MaclovingOnboarding.welcomeTitle,
            message: "Drag over any part of your screen, and TextPick turns the text there into text you can edit and copy.",
            items: [
                OnboardingItem(symbol: "lock", title: "Stays on this Mac", detail: "Recognition runs on this Mac. Captures are never saved or uploaded."),
                OnboardingItem(symbol: "text.alignleft", title: "Lines or paragraphs", detail: "Keep every line break, or join wrapped lines into paragraphs.")
            ]
        )
        OnboardingPage.permission(.screenRecording(
            reason: "TextPick needs Screen Recording to read the text in the area you select.",
            instructions: "Turn on TextPick in the list. If macOS asks, choose Quit & Reopen."
        ))
        OnboardingPage.shortcut(
            title: "Capture from any app",
            message: "Press the shortcut, then drag over the text you want.",
            keys: model.hotKey.keyCapLabels,
            note: "Esc cancels a capture, and Return captures the whole display. You can change the shortcut in Settings."
        )
        OnboardingPage.done(
            title: "You’re ready",
            message: "Start a capture whenever you need text from your screen.",
            items: [
                OnboardingItem(symbol: "text.viewfinder", title: "Capture Text", detail: "In the menu bar, in the TextPick window, and in File › New Capture."),
                OnboardingItem(symbol: "gearshape", title: "Settings", detail: "Automatic copying, the default format and recognition languages.")
            ],
            finishTitle: "Open TextPick"
        )
    }
}
