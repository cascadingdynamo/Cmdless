# How Cmdless works

[Overview](../README.md) · [Build and test](development.md)

## From a key press to a command

1. **Monitor** owns a Core Graphics session event tap on the main run loop. It checks permission, Secure Input, app eligibility and pause state. Unmatched events pass through unchanged.
2. **Context** tracks the foreground process through NSWorkspace. A serial queue reads Accessibility roles, subroles and Finder selection counts. It never requests typed text or field values. Generation counters discard replies from an earlier activation.
3. **Plan** compiles a lookup table when settings, layout or context change. Disabled apps bypass translation. Otherwise a custom profile takes precedence over global rules, then browser variants and built-in defaults. Duplicate inputs are removed. Stale focus uses a fallback plan without focus-dependent actions.
4. **Engine** matches the physical key code and exact modifiers. It rewrites ordinary translations in place and marks the event. It ignores marked events and keystrokes attributed to other processes. No synthetic modifier is held down.

A translated press retains its destination until key-up, even if the profile changes. Repeats require the same activation and an eligible default text action. Changing Shift can extend a selection. Sleep, tap loss and secure input clear held state. Two keyboards holding the same virtual key simultaneously cannot be distinguished.

## Finder cut

A fresh file selection and an enabled standard paste mapping allow Ctrl+X to become Finder Copy. A short series of deferred checks looks for one new pasteboard generation advertising a file URL within 600 ms. The monitor stores the generation and a two-minute deadline in memory. It does not request item contents. An eligible Ctrl+V consumes the matching generation once and translates to Option-Command-V. The engine pairs its release as usual.

Escape, focus loss to another app, settings changes, tap loss and sleep cancel the operation. The existing watchdog checks expiration and clipboard ownership only during a pending cut. Finder owns all file operations.

## Spotlight

Opting in adds modifier, mouse button and scroll events to the existing tap. These events pass through unchanged. A Command press arms the selected side. Other input cancels it. A release within 350 ms schedules a single check 12 ms later so macOS can process the physical release. The callback verifies the same activation, eligibility and released modifiers before posting a marked Command-Space pair. The diagnostic menu keeps only a short result in memory.

## Focus and recovery

Finder requires an observed file view in a standard window. Selection metadata expires after 320 ms and is invalidated on a fresh press. A coalesced refresh runs 35 ms later. Rename, open and Trash also require a selection.

Observed apps normally get a one-second fallback refresh. Finder and unobserved apps normally poll every 250 ms. Three consecutive unknown results outside Finder reduce polling to once a second. Reads share one in-flight request. An unobserved result still expires after 550 ms. Focus changes can race event delivery.

The watchdog checks permission, tap health and pause deadlines. Three interruptions in a rolling minute require Retry or relaunch. Manual pause clears the deadline. A timed pause stores a wall-clock deadline, checked on launch, wake and during polling. During normal pause or disable, the monitor allows pending releases to drain for up to two seconds before the next watchdog check.

## Preferences and layouts

The app stores versioned JSON in UserDefaults under `configuration`. Rule identity uses stable category keys and input codes. Old recognized settings migrate on load. An unreadable configuration disables translation and blocks replacement until confirmed. A profile is saved only after an explicit change or addition.

The keyboard layout mode is stored separately. KeyLayout reads the input source at startup, on source changes and on wake. UCKeyTranslate supplies plain, Shift and Command layers for recognized sources. Default mappings resolve to physical keys before event processing. Custom targets and Quick Pause retain their physical positions. A layout switch invalidates repeats while preserving pending releases.

## Network boundary

Only an explicit update check creates a GitHub request. Stable builds use the latest release endpoint. Previews compare numbered previews and stable tags from the release list. The ephemeral session disables credentials, cookies, URL caching and redirects. It does not download or install an app.
