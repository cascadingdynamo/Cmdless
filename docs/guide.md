# Using Cmdless

[Overview](../README.md) · [Development](development.md) · [Report a problem](https://github.com/cascadingdynamo/Cmdless/issues)

## Find the right setting

Open **Settings** from the menu bar keycap. A filled key means translation is active. An outline means keys pass through. Pause bars or an exclamation mark indicate that translation is paused or unavailable.

| Pane | Shortcut | Use it to |
| --- | --- | --- |
| General | ⌘1 | Enable translation, select a layout, set Quick Pause and manage login |
| Shortcuts | ⌘2 | Search, enable and customize mappings |
| Applications | ⌘3 | Override shortcuts or disable translation for one app |
| About | ⌘4 | Check for updates, read documentation or view the license |

Press **⌘F** to search applications in Applications or shortcuts elsewhere. Close Settings with **⌘W**, Escape or the red window button. If you hide the menu bar icon, open Cmdless again from Applications to recover Settings.

## Choose which shortcuts apply

In **Shortcuts**, search for an action such as Copy or a combination such as Ctrl+C, Control C or ⌘C. Search aliases include “plain text”, “incognito”, “properties” and “task manager”. Filter by category, enabled state or modification. A category must be on for its individual switches to take effect.

Select a row and press Space to toggle it. Press Return or double-click to edit a supported macOS destination. The editor warns when another enabled shortcut uses the same destination. Sharing a destination is allowed. Windows inputs are fixed. Quit, Finder and system destinations have extra restrictions. **Reset** restores the selected rule. **Restore Shortcuts** resets the global mappings.

**Ctrl+Q** and **Windows system** are off by default. Enabling Windows system can replace familiar Mac shortcuts on every attached keyboard.

| Optional shortcut | Behavior |
| --- | --- |
| Ctrl+Shift+Esc | Open Activity Monitor, with its separate switch enabled |
| Win+I | Open System Settings, with its separate switch enabled |
| Win+E | Open Finder |
| Win+L | Lock the Mac |
| Win+D | Show the desktop |
| Win+Shift+S | Copy a screen region to the clipboard |
| F14 | Copy the screen to the clipboard, with its separate switch enabled |

## Cut and paste

**Ctrl+X** cuts selected text. **Ctrl+V** pastes normally. **Ctrl+Shift+V** uses the destination app’s formatting. Cmdless sends **⌥⇧⌘V** for Paste and Match Style, or **⇧⌘V** in Chrome and Firefox. Support depends on the app. You can change the destination under **Shortcuts → Editing → Paste and Match Style**, or set an app-specific override. Cmdless leaves clipboard contents untouched.

On compatible PC keyboards, **Ctrl+Insert** copies and **Shift+Insert** pastes. **Shift+Delete** cuts in recognized text controls. Delete means the forward Delete key, not Backspace.

### Move files in Finder

1. Select files in a supported Finder window. Press **Ctrl+X**. Finder copies the selection. The originals stay in place.
2. Wait for the scissors icon in the menu bar. Open a destination folder in Finder.
3. Press **Ctrl+V** once. Cmdless sends Finder’s native **Move Item Here** command. Finder handles conflicts, permissions and any confirmation.

**Escape** or **Cancel Cut** in the menu cancels the move. Switching apps, changing the clipboard, pausing, or waiting two minutes also cancels it. The copied items remain on the clipboard. A subsequent Ctrl+V uses normal paste.

If the scissors do not appear, do not assume the move is armed. Check **Shortcuts → Finder → Cut files** and keep the normal Ctrl+V mapping enabled. If Finder cannot confirm the selection or the clipboard change, use **⌘C** followed by **⌥⌘V** instead. Only the clipboard change count and the availability of file URLs are checked. Cmdless never reads the paths or moves files itself.

In recognized text fields, Ctrl+X still cuts text. **Alt+Enter** opens Get Info for the selection. **Ctrl+Shift+N** creates a folder in a supported Finder view.

### Browsers

**F5** sends Reload. **Ctrl+Shift+N** opens a private window using ⌘⇧N in Safari and Chrome or ⌘⇧P in Firefox. Chrome uses ⌘⌥Right and ⌘⌥Left for next and previous tabs. Safari and Firefox keep their native Ctrl+Tab and Ctrl+Shift+Tab behavior, including Firefox’s tab order preference.

## Set up one application

The app you used before opening Settings appears under **Last Active**. Search by name or bundle identifier. Use **Add Application** for an app that is not listed. Changing the active app from the menu also saves a profile.

- **Inherit** uses global shortcuts, including when explicitly selected for a normally excluded app.
- **Custom** overrides individual settings. Returning to Inherit preserves those overrides for later.
- **Disabled** leaves the app’s keyboard controls alone, including the Win tap.

**Restore App Defaults** removes only the selected profile after confirmation. **General → Restore All Defaults** resets profiles, shortcut preferences, translation, login and menu settings. It preserves completed onboarding and macOS permissions.

## Tap Win for Spotlight

First verify **⌘Space** opens Spotlight. Then choose **General → Tap Win for Spotlight → Left, Right or Either**. Tap the selected key alone for less than 350 milliseconds. Cmdless sends ⌘Space, so a reassigned shortcut may launch another app.

macOS usually reports Win as Command and Alt as Option. The setting also applies to Mac Command keys. A hold, another key, a click, scrolling or a change of app cancels the gesture. Hold Option while opening the Cmdless menu to see the last tap result. This status stays in memory.

## Keyboard layouts

New installations use **Automatic**. Existing installations may retain **US physical positions**. Automatic follows the selected macOS input source. ANSI and ISO describe keyboard geometry, independently of language.

US and ABC are supported. British, German and French are experimental. With an unknown source, Automatic passes through letter and symbol mappings. Unavailable mappings remain saved. Some examples are bracket-based browser history on German and French keyboards and French tab selection on shifted number keys 3–5.

Custom outputs and Quick Pause stay on their recorded physical keys when you switch sources. Check the displayed labels after a switch. Some function keys require Fn.

## Pause and accessibility

Choose **Keep Paused Until Resumed** to cancel a timer without starting translation again. A timed pause expires even if the Mac sleeps past the deadline. A manual pause survives disabling and re-enabling Cmdless. Use **Resume** to end it.

To change Quick Pause, select it in General and press Control+Shift+Option with a letter. With VoiceOver enabled, Cmdless leaves Control+Option and Caps Lock combinations available to the reader. Use the Quick Pause button or menu. Full spoken navigation across macOS versions is still being tested.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Cmdless is missing from Accessibility | Choose **Request Accessibility Permission** in the menu. Use **Open Accessibility Settings** separately if needed. Add the copy selected by **Show Cmdless in Finder**. |
| Translation stopped after an update | Quit older copies. Check that the current app has permission and that translation is enabled. Remove a stale Cmdless entry if necessary. |
| Only one app is affected | Check its profile, the active category and the focused control. Secure Input and recognized secure fields suspend translation. |
| The menu shows Retry | Choose **Retry** after resolving the permission or input interruption. |
| Saved settings cannot be read | Quit and reopen the version that wrote them. Confirm replacement only if you intend to discard those settings. Translation remains off after replacement. |

## Remove Cmdless

Turn off **Launch at login**, quit Cmdless, remove its Accessibility entry and move the app to Trash. To also erase all local Cmdless settings and profiles, run `defaults delete local.cmdless.Cmdless` after quitting.
