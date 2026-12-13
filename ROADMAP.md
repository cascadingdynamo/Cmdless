# Cmdless roadmap

## 0.6.0 Preview 2 · Personal acceptance test

The owner will decide when to call a tested build v1. This preview is for hands-on validation on the owner's Mac. Leave optional features off until their behavior is understood.

1. **Start and recover.** Allow Accessibility for the exact build and check that the menu reports Active. Confirm a second launch leaves one instance. Test closing, reopening, hiding the menu icon and launch at login.
2. **Type in TextEdit.** Copy and paste harmless sample text once. Try both redo combinations, Shift selection, held arrows, native Command shortcuts and Ctrl+Q with its default setting. Switch apps with a key held. Check that an excluded app keeps its native controls.
3. **Try Spotlight.** Check that Command-Space opens Spotlight first. Choose Left in General. Tap the left Windows or Command key alone, then type a harmless query. Check that holds, Command-C, Command-Space, Command-click and the right key do not trigger an extra search. Turn it off and repeat.
4. **Pause and resume.** Test Quick Pause and manual resume, a five-minute pause, Keep Paused and waking past the deadline. Check that Spotlight stays inactive during a pause.
5. **Check layout and profiles.** Try Automatic with your normal source. Switch profiles, search, reset a test profile and verify the mode after relaunch. Confirm the original input passes through when a mapping is unavailable.
6. **Check the interface.** Visit all panes in light and dark mode. Test tab order, keyboard navigation and VoiceOver if available. With VoiceOver running, verify that Control-Option commands reach the reader and the Quick Pause button works.
7. **Check for updates.** Use About → Check for Updates. Confirm a result or an explicit network error. No download should start.

Report the build, keyboard type, input source, app, expected result and observed behavior. Never include passwords or private text. Quit this build before opening a previous copy. A previous version may need its own Accessibility approval.

## Post-v1 compatibility work

- Verify real British, German and French ANSI and ISO hardware independently. Check punctuation, number rows, source changes during held keys, USB and Bluetooth reconnects, sleep and wake, keyboard remaps and other keyboard families. Until then, retain preview labels.
- Validate Safari, Chrome, Firefox, third-party terminals, custom editors, IDEs, VMs, remote desktops and games. Cover Finder rename, search and Trash using disposable files. Test protected fields with harmless input, live permission recovery and macOS 13 keyboard navigation.
- Expand screen reader and keyboard-only coverage across OS versions. Investigate browser history on German and French and French tab selection without triggering system shortcuts.
- Revisit the controlled per-app resource trials as needed. Keep the regression checks for layout shifts and Settings lifecycle.
- Evaluate Developer ID signing and notarization for wider distribution.

## Deferred

Per-device profiles and integrated-terminal detection require separate design and testing. Finder cut-and-move and Alt+Print Screen remain unsupported. Automatic downloads, telemetry and arbitrary macros are outside scope.
