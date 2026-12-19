# Working on TextPick

## Build and run

```bash
./script/build_and_run.sh            # stop a running copy, build Release, launch
./script/build_and_run.sh --verify   # also verify the bundle, signature, and running process
./script/build_and_run.sh --test     # run the unit tests first
./script/build_and_run.sh --install  # copy to /Applications and launch the installed app
```

The app is built to `build/DerivedData/Build/Products/Release/TextPick.app`; `--install` copies it to `/Applications/TextPick.app`.

## First run

macOS asks for **Screen Recording** permission (System Settings › Privacy & Security ›
Screen & System Audio Recording). Turn on TextPick; if macOS asks, choose Quit & Reopen.

Builds are signed with your own team (automatic signing), so the permission survives rebuilds.
Debug builds use a separate bundle identifier (`com.macloving.textpick.debug`) and need their own
permission.

## Using it

| Action | How |
| --- | --- |
| Capture | ⇧⌘2 from any app (configurable), the Capture Text button, File › New Capture (⌘N), or the menu bar icon |
| Select | Drag in any direction. Esc cancels, Return captures the whole display under the pointer |
| Format | Lines / Paragraphs in the toolbar, or ⌘1 / ⌘2. Edits are kept per format |
| Copy | Copy Text button or ⇧⌘C (⌘C copies a selection in the editor) |
| Auto-copy | Settings › Copy automatically: Off, As Lines, or As Paragraphs. With “After copying: Close the window”, TextPick copies, shows a brief confirmation, and returns you to your app without opening the review |
| Captured image | Toolbar inspector button or ⌥⌘I |
| Text size | ⌘+ / ⌘- / ⌥⌘0 |

## Project layout

```
TextPick/
  App/        @main app, app delegate, main window controller
  Views/      main window states, review editor, selection overlay, settings, components
  Models/     output mode, recognized document, capture region, capture state machine, hot key
  Stores/     app model (capture pipeline), review session, preferences
  Services/   screen capture, text recognition, permission, clipboard, global hot key, login item
  Support/    coordinate math, line assembly, formatting, errors, commands, logging
Tests/        Swift Testing suites for the non-visual logic, plus a real Vision OCR test
Config/       Info.plist additions (Sparkle key), entitlements
script/       build_and_run.sh, app icon generator
```

Debug builds include launch arguments for UI verification (`Support/UITestHooks.swift`);
they are not compiled into Release.
