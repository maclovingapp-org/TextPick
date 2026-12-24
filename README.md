<p align="center">
  <a href="https://macloving.app/apps/textpick"><img src="docs/icon.png" width="128" height="128" alt="TextPick app icon"></a>
</p>

<h1 align="center">TextPick for Mac</h1>

<p align="center"><strong>Grab text from anywhere on your screen.</strong></p>

<p align="center">
  <img alt="macOS: 26+" src="https://img.shields.io/badge/macOS-26%2B-1f6feb">
  <img alt="Mac: Apple silicon" src="https://img.shields.io/badge/Mac-Apple%20silicon-444">
  <img alt="License: GPL-3.0" src="https://img.shields.io/badge/License-GPL--3.0-2ea043">
  <img alt="Price: Free" src="https://img.shields.io/badge/Price-Free-8957e5">
</p>

<p align="center">
  <a href="https://macloving.app/download/textpick"><strong>Download</strong></a> ·
  <a href="https://macloving.app/apps/textpick">Website</a> ·
  <a href="#features">Features</a> ·
  <a href="#questions">Questions</a> ·
  <a href="https://macloving.app/support">Support</a>
</p>

Copy text out of images, videos and apps that won't let you select it, without retyping a word.

<!-- screenshot: docs/screenshot-light.png and docs/screenshot-dark.png go here once they exist -->

## What it does

TextPick is a small Mac utility for text you can see but can't select. Press a shortcut, drag over part of the screen, check what it read, and copy it.

It's handy for anyone who works from slides, screenshots, paused videos or apps that lock their text.

Use it to:

- Quote a line from a video or slide
- Pull an error message out of a screenshot
- Move text from a locked app into your notes

## Features

- **Global shortcut:** Start a capture from any app with ⇧⌘2, or a shortcut of your own.
- **Any area:** Drag in any direction to select, or press Return to read the whole display.
- **Lines or paragraphs:** Keep line breaks as they appear, or join wrapped lines while lists and headings stay put.
- **Review and edit:** Fix the text before copying, and check it against the captured image.
- **Auto-copy:** Copy right after capture and go back to your app without opening the review.
- **Language detection:** It works out the language by itself, or you can set the ones you prefer.
- **Menu bar access:** Capture from the menu bar icon, and open at login if you like.

## Install

1. [Download TextPick](https://macloving.app/download/textpick) from macloving.app.
2. Open the disk image and drag TextPick to Applications.
3. Open it. TextPick checks macloving.app for updates and installs them when you agree.

The download is signed and notarized by Apple. It's free, with no Macloving account.

## Requirements

- macOS 26 or later
- A Mac with Apple silicon

### Permissions

| Permission | Why |
| --- | --- |
| Screen & System Audio Recording | Lets TextPick read the area of the screen you select so it can recognize the text. |

## Privacy

- **Network:** Text recognition works offline. The only network use is checking macloving.app for updates.
- **Your data:** Captures stay in memory and are discarded with each result. Text goes to your clipboard only, and only your settings are saved.
- **AI:** Text recognition uses Apple's Vision framework on your Mac. No AI service or account is involved.

Read the full [privacy policy](https://macloving.app/privacy).

## Questions

### Does it need Accessibility or Input Monitoring access?

No. The global shortcut works without either one.

### What if ⇧⌘2 is already taken?

TextPick tells you when macOS or another app is using a shortcut, so you can pick a different one in Settings.

### Will it keep code in shape?

Yes. Text that looks like code keeps its exact line structure, even in Paragraphs view.

## Build from source

You need Xcode 27 or later.

```bash
git clone https://github.com/maclovingapp-org/TextPick.git
cd TextPick
open TextPick.xcodeproj
```

Pick the **TextPick** scheme, choose your own team under Signing & Capabilities, and press Run.

[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) explains how the code is laid out and tested.

## Help and contributing

- Found a bug or have an idea? [Open an issue](https://github.com/maclovingapp-org/TextPick/issues).
- Want to send a change? Read [CONTRIBUTING.md](CONTRIBUTING.md) first.
- Found a security problem? Please report it privately. [SECURITY.md](SECURITY.md) explains how.

## More free Mac apps from Macloving

- [BrowserPick](https://github.com/maclovingapp-org/BrowserPick): The right browser for every link.
- [Clonewell](https://github.com/maclovingapp-org/Clonewell): Keeps a complete, verified copy of your Mac on another disk, up to date on a schedule and simple to restore.
- [Crossmount](https://github.com/maclovingapp-org/Crossmount): Read and write Windows and Linux disks on your Mac, right in Finder.
- [Edgehop](https://github.com/maclovingapp-org/Edgehop): Use one keyboard and mouse for your Mac and the PC beside it, moving the pointer across the shared screen edge.

See [all apps](https://macloving.app/apps).

## License

TextPick is released under the [GPL-3.0 license](LICENSE). Third-party parts keep their own licenses.

The Macloving and TextPick names, logos and icons are not covered by that license. Please use your own if you publish a changed version.

© 2026 Macloving, a Space Cherries LLC product.
