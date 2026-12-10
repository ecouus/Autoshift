# Autoshift

**English** · [简体中文](README.md)

Autoshift is a native macOS menu bar app that automatically switches input sources by application. It also lets you switch directly with global keyboard shortcuts. It supports Apple Silicon and Intel Macs running macOS 14 or later.

[Download the latest DMG](https://github.com/ecouus/Autoshift/releases/latest)

## Install and get started

1. Download and open `Autoshift-*-macOS-universal.dmg`, then drag `Autoshift.app` to Applications.
2. Open Autoshift, then use **Rules** to choose an input source for each app or record a global shortcut.
3. Close the settings window to keep Autoshift running in the menu bar. Open **General** to change how input-source hints appear or enable launch at login.
4. Choose **English** or **简体中文** under **General → Language**. Autoshift remembers your selection.

The release is ad hoc signed and has not been notarized by Apple. If macOS blocks the first launch, verify that you downloaded it from the release page above and follow Apple’s instructions for **Open Anyway** in **System Settings → Privacy & Security**. [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445)

## Screenshots

<p align="center">
  <a href="docs/screenshots/rules-en.png"><img src="docs/screenshots/rules-en.png" alt="Application rules in English" width="46%"></a>
  <a href="docs/screenshots/settings-en.png"><img src="docs/screenshots/settings-en.png" alt="General settings in English" width="46%"></a>
</p>

## Features

- **Per-app input sources** set a global default, bind individual apps, drag an `.app` into the rules list, or bind the frontmost app from the menu bar.
- **Global shortcuts** switch directly to an input source with a custom key combination.
- **Input-source hints** choose a top-right popup, a chip near the notch, or a menu bar badge. Hints disappear after about 1.5 seconds. The notch hint moves to the top center on displays without a notch, and the menu bar hint uses the top-right popup if the icon is hidden.
- **macOS integration** launch at login, check for conflicting system settings, and import or export rules as local JSON files.

## Build from source

The macOS Command Line Tools with Swift 5.10 or later are sufficient.

```bash
# Build, install to /Applications/Autoshift.app, and open the app
./scripts/build_app.sh --install --open

# Build a universal DMG and its SHA-256 checksum
./scripts/build_app.sh --universal --dmg
```

The DMG and checksum are written to `dist/`. With both files in the same directory, verify the download using `shasum -a 256 -c Autoshift-*-macOS-universal.dmg.sha256`.

## Permissions

- Automatic switching, global shortcuts, and all hint styles work without Accessibility permission.
- If macOS overrides your rules, turn off **Automatically switch to a document’s input source** under **System Settings → Keyboard → Input Sources → Edit**.

## License

[MIT](LICENSE)
