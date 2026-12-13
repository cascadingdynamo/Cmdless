# Compatibility and verification

## 0.6.0 Preview 4

The candidate adds opt-in Win/Command tap for Spotlight, manual preview release checks, Quick Pause naming and screen reader accommodations. Tests covered gesture timing, cancellation, side selection, simulated VoiceOver modifier handling and the unchanged engine replay. Spotlight tests use a counter instead of posting keystrokes. Actual keyboard behavior, Spotlight configuration and spoken VoiceOver output require a live check. See [the checklist](ROADMAP.md).

## 0.6.0 Preview 1

The selected source on the development Mac was US with ANSI geometry. 1,131 layout checks passed using installed Apple data for US, ABC, British, German and French with ANSI and ISO type parameters. These tests do not switch the system source or simulate a physical keyboard. Real ISO, external keyboard changes and non-US apps still need hands-on checks.

The 566 existing checks, synthetic copy/paste, shortened watchdog, 21 synthetic callback cases and offscreen appearance and geometry tests passed. Scripts/replay.sh compared 100,000 generated decisions against the archived 0.5.4 engine in compatibility mode. The configuration fixture survived an upgrade, edit and rollback to the 0.5.4 decoder. The preview itself has not replaced the trusted local app. See ROADMAP.md for the remaining release checks.

## 0.5.4 performance preview

566 automated checks passed alongside the synthetic copy and paste and timed watchdog tests. Scripts/benchmark.sh times the callback with in-memory events, without posting input or installing a tap. Run with a non-Finder app active and Secure Input off. In a paired 10,000-event test per path, p99 for unmapped presses went from 125 to 84 ns. Mapped press p99 was 125 ns on both builds. Clock overhead was 42 ns at p99. The harness uses a synthetic editing plan, so live dispatch, final app response, Finder and rapid foreground changes still require separate verification.

Measure desktop resource use separately with Scripts/Measure.swift. Compare like-for-like windows with the tap enabled throughout. Separate a fresh menu launch from the same process after browsing Settings. RSS includes shared pages and differs from physical footprint.

## 0.5.3 preview

The shortcut tables and both sidebars reserve scrollbar space with traditional macOS scrollbars. The renderer runs with both traditional and overlay preferences and checks content and column widths across full, filtered, empty and restored results in the application list and both rule tables.

## 0.5.2 preview

Shortcuts and Applications share one row layout. Inherit and Custom keep the same table identity and use a fixed-height footer. The renderer checks the table frame before and after both mode changes. Confirm scroll position, keyboard focus and mode changes on real hardware as well.

## 0.5.1 preview

A startup run had an enabled tap in only 50 of 61 samples and was excluded. A separate 60-second desktop run had an enabled tap in 61 of 61 samples. CPU time was 3.997 seconds (6.661% of one core). Physical footprint median was 66.31 MiB with a sampled peak of 137.19 MiB. Median RSS was 156.41 MiB. Desktop activity was uncontrolled. Results do not establish a gain or regression against 0.5.0. Both CPU and memory warrant further work.

Shortcuts and Applications share opaque inset lists and primary search geometry. The offscreen test requires the same field bounds in both panes for each appearance. Key releases reuse the saved key-down action without checking focus freshness or foreground status again. Application discovery skips unrelated background launches and avoids rescanning for new profiles already in the list.

## 0.5.0 preview

During 60.01 seconds of uncontrolled desktop use the tap was enabled at all 61 samples. CPU time was 2.470 seconds (4.116% of one core). Median physical footprint was 53.78 MiB, sampled peak 54.08 MiB, and median RSS 130.86 MiB. The sampler’s five-second CPU delta agreed with ps within 0.01 seconds. A separate stack sample showed Accessibility IPC waits. Waiting time does not establish CPU cost. Controlled idle performance remains open.

557 checks passed alongside the synthetic copy/paste test and a shortened real-time watchdog test. The offscreen renderer checked all four navigation labels in light and dark appearances, a 32-point title bar, the close control and sidebar updates after adding, toggling and removing a test profile without closing Settings. GitHub version checks used local fixtures only. No release source is configured.

Physical input, live app launch and termination notifications, sleep and wake, real-duration pause, actual GitHub responses and controlled idle resource use remain unverified on 0.5. US physical positions only.

## 0.4.2 validation status

Two uncontrolled one-minute samples with Accessibility enabled after closing Settings used 3.33 and 1.51 CPU seconds (5.55% and 2.52% of one core). The second sample showed about 189 MiB RSS. These exceed the proposed idle targets. A separate sample reported 75.3 MB physical footprint, a different memory measure. Repeat under controlled idle conditions before 1.0.

508 automated checks passed. New coverage includes mixed menu and settings transitions, navigation repeats with modifier changes, legacy Quit customization, observer retry timing, shortcut names and punctuation. Synthetic matching averaged 70 ns per event and match plus rewrite measured 125 ns at p99 on one run. These are isolated measurements. Physical navigation, Finder timing, VoiceOver, prolonged idle behavior and macOS 13 fallback keyboard handling still need validation.

## 0.4.1 validation status

Preview on macOS 27.2.1, Apple silicon. 0.4 is a validation candidate. The 0.1 TextEdit result does not verify 0.4. Release 1.0 remains gated on repeatable everyday use.

- 468 automated checks passed, including migration, unsafe outputs, recovery, application mode restoration and Finder selection requirements. Synthetic matching averaged 59 ns/event. Synthetic key-down matching and rewriting at the 99th percentile measured 166 ns over 20,000 samples. Neither includes live event delivery, system checks or application response.
- The offscreen render test checks the four toolbar titles, all menu symbols and renders each settings pane in both appearances.
- Unverified on 0.4 until checked on a trusted installation: physical keyboard behavior, sustained idle performance, VoiceOver, sleep/wake, login registration, permission changes and live cross-application compatibility. Chrome, Firefox, Xcode and a third-party terminal were unavailable here.
- For a clean install test, extract to a new folder and verify the signature. Launch twice, confirm one process, grant Accessibility manually, try copy and paste in TextEdit, then quit and remove the test copy. Keep normal user preferences intact.

### 0.4.0 evidence

The owner confirmed a physical copy/paste test produced the phrase twice on the earlier 0.4.0 build. The practice field was removed in 0.4.1. A second launch from an extracted ZIP left one running instance. The test copy was removed. Neither test proves broad application or hardware compatibility.

A 30-second 0.4.0 sample after closing Settings consumed 1.55 seconds of CPU time (approximately 5.2% of one core) and RSS rose from 188 to 192 MiB. Background conditions were uncontrolled. Both exceed the proposed idle targets and need profiling in an extended menu-only session before 1.0. No keyboard history was collected.

## Compatibility matrix

| Area | Status | Evidence or limitation |
|---|---|---|
| TextEdit Ctrl+C and Ctrl+V | Manually verified on initial build | Owner confirmed a single paste. Keyboard model unspecified. |
| Settings and engine | Initial UI integration checked | Active tap, Accessibility granted, Terminal disabled profile, pause and resume observed. |
| Missing permission | Probe checked | Untrusted command-line probe returned no tap. Live revocation remains untested. |
| Other editing and native Command | Implemented, unverified live | Exact matches only. Test both redo combinations, extra modifiers, Ctrl+Q off and native copy/paste. |
| Text navigation | Partial | AX text areas, text fields and combo boxes outside Finder. Custom editors and web content may pass through. Test held keys, selection and both delete directions. |
| Safari | Implemented, unverified live | Downloads ⌥⌘L, history ⌘Y, reload from origin ⌥⌘R. Tab numbering depends on Safari preferences. |
| Chrome | Implemented, unverified live | Downloads ⇧⌘J, history ⌘Y, hard reload ⇧⌘R. ⌘9 selects the last tab. |
| Firefox | Implemented, unverified live | Downloads ⌘J, history sidebar ⇧⌘H, hard reload ⇧⌘R. |
| Finder | Partial, unverified live | Requires a recognized file view. New folder and navigation also work without a selection in the rule tests. Test in a disposable folder, including rename/search and no selection. Delete maps only to ⌘Backspace. Finder controls, view modes and focus races can affect detection. |
| Finder cut and move | Unsupported | No reliable verified association between a copy operation and subsequent paste. No clipboard access or independent file deletion. |
| Terminal, iTerm2, Warp and other listed terminals | Implemented, unverified live | Test native Ctrl+C, D, Z, L, A and E. |
| VS Code, Xcode, JetBrains IDEs | Partial | Excluded as whole apps. No reliable universal distinction between integrated terminal and editor. Test an Electron app separately. |
| Remote desktops, VMs and games | Partial | Known IDs and game bundle categories excluded. Disable unrecognized apps manually. |
| System shortcuts | Opt-in, unverified live | Native ⌃⌘Q, F11 and ⌃⇧⌘4 rely on system shortcuts. Win+E opens the home folder. |
| Print Screen | Partial | Only where delivered as F14, separately off by default. Alt+Print Screen unsupported. |
| Secure fields | Implemented, unverified live | Test protected input without entering real credentials. |
| Built-in, USB and Bluetooth keyboards | Unverified by device | Test reconnect, Fn keys, modifier settings and simultaneous input. |
| Per-device profiles | Deferred | One rule set for all keyboards. International layouts and Intel builds unverified. |

Browser profiles were reviewed against [Apple](https://support.apple.com/guide/safari/keyboard-shortcuts-and-gestures-cpsh003/mac), [Google](https://support.google.com/chrome/answer/157179?hl=en) and [Mozilla](https://support.mozilla.org/en-US/kb/keyboard-shortcuts-perform-firefox-tasks-quickly). Documentation coverage varies. Verify each browser separately, including Alt+arrows outside text, Ctrl+Tab pass-through, zoom and tab selection.

## Historical 0.1 measurements and remaining checks

- The optimized rule suite passed 266 checks. An additional synthetic event prototype covered copy/paste pairs, native Command, simulated terminal exclusions and recursion. One million synthetic key events averaged 55 ns per event for matching and state tracking on this machine. This excludes system dispatch, focus checks and event rewriting.
- Two initial-build process snapshots with the settings window open showed 2.9% CPU and 115,616 KiB RSS at 45 seconds, then 4.1% and 189,728 KiB at 168 seconds after UI testing. These samples include UI activity. Measure sustained menu-only idle CPU and memory after installation, especially after the focus polling changes.
- Before everyday use, retest physical copy/paste and native shortcuts on the packaged revision. Check quick app switches, configuration changes while held, Quick Pause, sleep/wake, permission revocation and recovery, launch at login, icon hiding/reopen, installation and removal. No complete end-to-end latency, endurance or distribution testing yet.

The packaged settings layout was checked offscreen with `Scripts/render.sh`. The four native segment titles were present in a 396-point control. This check does not start the event tap or exercise physical input.
