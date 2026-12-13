<p align="center">
  <img src="docs/Cmdless.png" width="104" height="104" alt="">
</p>

<h1 align="center">Cmdless</h1>

<p align="center">
  Windows shortcuts in your Mac menu bar.<br>
  Use <kbd>Ctrl</kbd> + <kbd>C</kbd> to copy and keep <kbd>⌘</kbd> + <kbd>C</kbd> working too.
</p>

<p align="center">
  <a href="https://github.com/cascadingdynamo/Cmdless/actions/workflows/ci.yml"><img src="https://github.com/cascadingdynamo/Cmdless/actions/workflows/ci.yml/badge.svg?branch=main" alt="macOS checks"></a>
  <a href="https://github.com/cascadingdynamo/Cmdless/releases/latest">Download for Apple silicon</a> ·
  <a href="docs/guide.md">User guide</a> ·
  <a href="https://github.com/cascadingdynamo/Cmdless/issues">Issues</a> ·
  <a href="LICENSE">MIT license</a>
</p>

Cmdless translates selected keyboard shortcuts into native macOS commands. Set your preferences once, then choose which apps should keep their own controls. Translation runs locally and works offline.

## Get started

The downloadable app targets **macOS 13 or later on Apple silicon**. It is ad-hoc signed and unnotarized, so macOS may block the download. You can also [build from source](docs/development.md).

1. Quit any older copy. Unzip the [latest release](https://github.com/cascadingdynamo/Cmdless/releases/latest), move **Cmdless.app** to **Applications**, then open it.
2. Choose **Request Access**. In **System Settings → Privacy & Security → Accessibility**, enable Cmdless.
3. Open TextEdit and look for **Active** in the Cmdless menu. Select some text, press **Ctrl+C**, then **Ctrl+V**.

If Cmdless is missing from Accessibility, choose **Show Cmdless in Finder** from its menu and drag that copy into the list. An update may require fresh approval.

## Everyday shortcuts

| Action | Press | Where it works |
| --- | --- | --- |
| Copy, paste, cut | Ctrl+C, Ctrl+V, Ctrl+X | Editing controls |
| Paste and match style | Ctrl+Shift+V | Apps that support matching formatting or plain-text paste |
| Copy or paste with Insert | Ctrl+Insert, Shift+Insert | Keyboards that report Insert to macOS |
| Cut selected text | Shift+Delete | Recognized text fields with forward Delete |
| Undo and redo | Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z | Apps with native undo and redo |
| Move by word | Ctrl+← or Ctrl+→ | Recognized text fields. Add Shift to select |
| Go to the start or end of a line | Home or End | Recognized text fields |
| Reopen a tab | Ctrl+Shift+T | Safari, Chrome and Firefox |
| Open a private window | Ctrl+Shift+N | Safari, Chrome and Firefox |
| Reload a page | F5 | Safari, Chrome and Firefox |
| Next or previous tab | Ctrl+Tab, Ctrl+Shift+Tab | Native in Safari and Firefox, translated in Chrome |
| Get Info | Alt+Enter | Selected Finder items |
| Move files | Ctrl+X, then Ctrl+V | Supported Finder views. Wait for the scissors icon |
| Rename a file | F2 | Supported Finder views with a selection |
| Open Spotlight | Tap Win alone | Optional in General |

Search **Shortcuts** by action or key combination. In **Applications**, choose **Inherit**, **Custom** or **Disabled** for each app. Common terminals, development tools and remote desktops keep their native shortcuts by default.

**Quick Pause** stops translation until you resume it. Press **Control+Shift+Option+P** in an enabled app or use the menu. For a short break, choose **Pause Translation** for 5 minutes, 15 minutes or an hour.

## Privacy and updates

Cmdless needs Accessibility to translate key events and identify the focused control. For a Finder cut, Cmdless checks the clipboard change count and whether file URLs are available. It never reads the URLs, records typed text or sends analytics. Preferences and app profiles stay on your Mac.

**About → Check for Updates** contacts GitHub only when you ask. You choose whether to download and install a release.

## Documentation

- [User guide](docs/guide.md) covers keyboard layouts, Spotlight, VoiceOver, profiles and troubleshooting.
- [Development guide](docs/development.md) covers local builds, tests, performance measurements and releases.
- [Architecture](docs/architecture.md) explains event handling and focus detection.

[Open issues](https://github.com/cascadingdynamo/Cmdless/issues) track compatibility testing and future work. When reporting a problem, include your macOS version, keyboard layout, app and reproduction steps. Use sample text and omit private information.
