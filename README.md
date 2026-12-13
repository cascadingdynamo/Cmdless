# Cmdless — Keep Control.

Use familiar Windows shortcuts on a Mac without giving up native Command shortcuts. Cmdless is an offline Swift menu bar utility. [0.6.0 Preview 4](https://github.com/cascadingdynamo/Cmdless/releases/tag/v0.6.0-preview.4) is a test build for Apple silicon. The deployment target is macOS 13 because login registration uses SMAppService. Only macOS 27.2.1 on arm64 has been exercised.

**Testing only.** The downloadable build is ad-hoc signed and has not been notarized. macOS may block it. You can review the source and build it locally. See the [acceptance checklist](ROADMAP.md) before relying on this version.

## Install and use

1. Quit any running copy of Cmdless. Expand the ZIP and drag Cmdless.app to Applications. No development tools are needed to run the compiled app.
2. Open Cmdless. Choose **Request Access** and allow that copy of Cmdless under System Settings → Privacy & Security → Accessibility. Accessibility lets the app change matching key events and check the focused control. If needed, remove the old Cmdless entry and add this exact copy with the + button. Check General again. Retry is available if the tap fails to start. Moving or rebuilding an ad-hoc signed copy may require renewed permission. After onboarding, the menu bar icon shows an exclamation mark when permission is missing. An enabled, unpaused installation can request access once per new build after onboarding. If the prompt does not appear, choose **Open Accessibility Settings…** in the Cmdless menu. If Cmdless is missing, use **Show Cmdless in Finder** and drag the selected app into the Accessibility list.
3. Check for **Active** in the Control keycap menu. A filled key means active, an outline means pass-through, and pause bars or an exclamation mark indicate paused or unavailable status. In TextEdit, select sample text and try Ctrl+C and Ctrl+V. Choose Pause Translation for 5 minutes, 15 minutes, 1 hour or until resumed. Resume early or choose Keep Paused Until Resumed to cancel the timer. The menu also lets you exclude the foreground app or open Settings. The default Quick Pause is **Control + Shift + Option + P** in enabled apps. Quick Pause always requires manual resume in the menu or General.
4. Optionally turn on **Launch at login** in General. Approve in Login Items if macOS asks. If the menu icon is hidden, open Cmdless again from Applications.

## Tap Win for Spotlight

In General, choose Left, Right or Either. This is **off by default**. Quickly press and release the selected Windows key alone within 350 ms. Cmdless sends [Command-Space](https://support.apple.com/guide/mac-help/windows-keys-on-a-mac-keyboard-cpmh0152/mac), so check what that shortcut does on your Mac first. If you reassigned it to another app, that app may open instead.

The same setting applies to Mac Command keys. Cmdless sees the modifier reported by macOS and cannot identify the physical Windows logo. Other keys, modifiers, mouse clicks, scrolling and app changes cancel a pending tap. Existing Command shortcuts pass through. Pausing Cmdless or disabling it for an application also disables the gesture.

If a tap fails, check that Command-Space works in the same app. Hold Option while opening the Cmdless menu to see the last gesture result. This status stays in memory and contains no typed text.

## Screen readers and keyboard access

Settings uses native controls and spoken names for shortcut keys. With VoiceOver active, Cmdless yields Control-Option combinations and shortcuts marked with Caps Lock to accommodate [VoiceOver commands](https://support.apple.com/guide/voiceover/control-your-mac-with-keyboard-commands-vo2681/mac). Use the **Quick Pause** button in General or Pause Translation in the menu instead of the recorder shortcut. Testing with a person using VoiceOver is still pending. Other screen readers may have different modifier keys.

## Keyboard layout

General → Keyboard layout shows the macOS input source and the keyboard type macOS reports. **Automatic** follows source changes and wake without changing system settings. Fresh installs use Automatic. Existing configurations retain **US physical positions** until you opt in. Restore All Defaults returns to US physical positions.

Automatic recognizes the Apple US, ABC, British, German and French sources on ANSI and ISO keyboard types. The latter three sources are experimental. Hardware tests are pending. [Apple’s keyboard guide](https://support.apple.com/en-us/102743) illustrates the different Return keys. The same input source may be selected on either type.

A saved override and the Quick Pause chord stay on their physical keys. Check their current labels after switching. If a mapping is ambiguous, unsafe or unavailable, Cmdless preserves it in settings and passes the original key through. This includes French tab shortcuts 3–5 with shifted number keys and bracket-based browser history shortcuts on German and French. Unknown sources in Automatic pass letter and symbol shortcuts through. Layout-independent navigation and Quick Pause remain available in eligible apps.

## Shortcuts

- **Editing** includes copy, paste, cut, select all, undo, both redo combinations, save, save as, find, new, open, print and close. Ctrl+Q is off by default.
- **Text navigation** includes line and document boundaries, word movement, Shift selection and word deletion in recognized text controls.
- **Browsers** include tabs, history, downloads, bookmarking, zoom, navigation and reload in Safari, Chrome and Firefox.
- **Finder** uses native operations in detected selections. File cutting is unavailable. For moves, use Finder’s native Command+C and Option+Command+V.
- **Windows system** is off by default. Enabling it replaces Command+E, L, D and Shift+Command+S on every keyboard with Finder, lock, desktop and region screenshot. This can replace Eject, address bar focus, Bookmark, Duplicate or Save As. F14 screen capture has a separate switch.

Switch panes using the tabs or Command+1 through Command+4. Use the red close button, Escape or Command+W to close Settings. In General, select Quick Pause and press Control+Shift+Option with any letter. In Shortcuts, search by action, Ctrl+C, Control C or ⌘C. Filter by category, enabled or modified. Select a category in the sidebar, or use the app-specific category picker, to enable or disable that group. Command+F searches the app list in Applications and shortcuts elsewhere. With a row selected, use Space to toggle it or Return to edit it. Search understands arrow names, Plus, Minus and differences in modifier order. Select a row and use Reset to restore that mapping. Double-click a row or choose Edit to change a supported destination chord. Inputs are fixed. Quit, Finder and system actions are fixed for safety. A category must be on for its individual switches to work.

Applications pins the app you came from under Last Active. Running apps appear automatically. Known installed apps and saved profiles also appear while closed. Search by name or bundle identifier. Add Application saves a profile for an app you choose. A menu change also saves a profile. Inherit previews the shortcuts that apply to this app. Custom overrides selected global settings. Inherit uses global settings even for a normally excluded app. Restore App Defaults removes just the selected profile after confirmation.

General → Restore All Defaults resets the enabled state, pause shortcut, menu icon, launch at login, shortcuts and all application profiles after confirmation. It preserves completed onboarding and macOS permissions. Shortcuts → Restore Shortcuts resets only global shortcut settings.

External Windows keys usually arrive as Command, Alt as Option and Ctrl as Control. System Settings → Keyboard → Keyboard Shortcuts → Modifier Keys can change that interpretation. Rules apply across keyboards. Some function keys require Fn.

Upgrading from 0.1 migrates recognized shortcut names to stable IDs. Unknown legacy entries and unsafe destinations are discarded. Redundant global Chrome defaults revert to each browser’s defaults. Local overrides take precedence. Quit and deletion destinations are restricted. Only default text navigation and word deletion repeat. A held Ctrl+arrow can transition to Shift selection or ordinary arrow movement. A legacy customized Quit output is disabled during migration.

## Privacy and removal

The supplied build works offline. No accounts, analytics, keyboard history, clipboard inspection or recorded text. The list of running apps stays in memory while you browse Applications. Only preferences and app profiles persist locally. Secure Input and recognized secure fields bypass translation. Quit Cmdless to remove its event tap immediately.

To uninstall, turn off Launch at login, quit, remove the Accessibility entry and move Cmdless.app to Trash. To erase saved settings as well, run `defaults delete local.cmdless.Cmdless` after quitting.

## Optional release checks

Choose **About → Check for Updates** to contact [GitHub Releases](https://github.com/cascadingdynamo/Cmdless/releases). Preview builds compare numbered previews and stable versions from the recent releases list. Stable builds use the latest stable release. GitHub receives the request and your IP address. No typing, preferences or app list are sent. Cmdless never checks in the background or downloads or installs updates.

## Build

With Apple command-line tools and a current macOS SDK, run from the project directory

```sh
Scripts/test.sh
Scripts/render.sh
Scripts/build.sh
```

The build produces an optimized host-architecture app in `build/0.6.0-preview.4/Cmdless.app` and a ZIP in `build/`. Tested toolchain is Swift 6.4.2. No third-party dependencies. The package has a local ad-hoc signature. Gatekeeper may reject a downloaded copy. For general distribution, use Developer ID Application signing, hardened runtime, notarization and stapling following [Apple’s guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution). The project uses the MIT license.

See [the roadmap](ROADMAP.md), [compatibility and tests](COMPATIBILITY.md) and [architecture](ARCHITECTURE.md).

## License

[MIT License](LICENSE) © 2026 Cmdless contributors.
