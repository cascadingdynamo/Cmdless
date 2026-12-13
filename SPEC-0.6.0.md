# Cmdless 0.6.0 · Performance and keyboard layouts

**Historical planning draft. See [the roadmap](ROADMAP.md) for current release scope.** · Baseline 0.5.2 · Apple silicon · macOS 13+ · MIT

An idle Cmdless should be difficult to notice in Activity Monitor. Changing between supported keyboard layouts should keep the shortcuts printed in Settings accurate. Preserve native Command shortcuts, user profiles, local operation and the existing permission model.

## 1. Release order

1. Establish reproducible 0.5.2 baselines and instrument the callback in a development build.
2. Reduce measured idle work and retest foreground switching, protected fields, Finder and pause recovery. Performance is required for 0.6.0.
3. Validate British QWERTY, then German QWERTZ and French AZERTY independently. Ship only layouts that pass the matrix below. A candidate with no verified additional layout stays a 0.5.x performance patch.
4. Repeat the full resource and regression suite with layout detection enabled. Keep 1.0 reserved for sustained daily use.

## 2. Performance acceptance criteria

These are proposed budgets. The uncontrolled samples in COMPATIBILITY.md provide context only.

| Scenario | Proposed gate | Evidence |
|---|---|---|
| Enabled, Settings closed, idle in TextEdit, Finder and a browser | Under 0.5% of one core in each scenario | Median of three five-minute runs per app |
| Paused, disabled and excluded app | Under 0.2% of one core per state | Same protocol, report tap state separately |
| Menu only, before and after opening Settings | Median physical footprint below 60 MiB in both cases | Report RSS and sampled peaks separately |
| Reopen Settings 20 times, visit every pane and close | Warm footprint growth at most 5 MiB after settling | Compare after cycles 5 and 20 with a 60-second settle |
| Key processing | Full callback p99 under 1 ms on both matches and misses, no tap timeouts | At least 10,000 events per path in a controlled test harness, plus live smoke test |
| Layout switch | No translation with a stale mapping, no mismatched releases | Exercise switches during held keys, repeat, wake and app changes |

### Reproduce the measurements

Use a release build on the same Mac, power mode and OS for each comparison. Record version, test scenario and whether Settings has already opened. Verify one instance, Accessibility enabled and the intended foreground app. Leave the machine awake, allow 60 seconds to settle, then avoid interaction. Schedule the sampler before focusing the test app. Do not include builds or profiling sessions in idle runs.

```sh
swiftc -O Scripts/Measure.swift -o build/measure
sleep 60 && build/measure "$(pgrep -x Cmdless)" 300
```

The external sampler reports CPU time divided by elapsed time, sampled physical footprint, RSS and enabled tap counts. Reject enabled runs with missing tap samples or a changed PID. Verify pause and disable after release draining. An excluded app can retain an active tap. Keep each raw summary alongside the median. Measure normal interactive use separately.

For latency, use a monotonic clock and fixed-size aggregate histograms in a development-only harness exercising Monitor.receive, including guards, matching, rewriting, key-up and early returns. Report p50, p95, p99 and maximum for each path, with the cost of the measurement itself. Never log key codes, text, app names or event streams. Existing Engine timing covers only part of this path. Check real typing and repeats separately because callback duration excludes event delivery and application processing.

### Engineering work, in priority order

- Count watchdog ticks, focus requests, failed observer registrations, plan rebuilds and UI updates per scenario. Compare CPU samples with wall-clock waits. Investigate the main thread and focus queue independently.
- Separate timer health checks from foreground changes. Coalesce redundant focus requests, preserve the single outstanding query and discard late responses. Prefer notifications and bound fallback work when observation fails. Keep the one-second health deadline and timed resume behavior.
- Preserve Finder’s 320 ms freshness limit, selection requirements and post-key invalidation. If focus becomes stale, use the restricted fallback. Never extend freshness to improve a benchmark. Check protected input before matching.
- Keep layout resolution, file access, network I/O and Accessibility requests outside the event callback. Profile app icon retention and SwiftUI updates after closing Settings. Cache only while the pane needs the data.
- Change one variable at a time. Retain an optimization only with a measured gain or demonstrated removal of redundant work and passing safety tests.

## 3. Keyboard layout behavior

**General → Keyboard layout** shows the effective layout and offers Automatic or US physical positions. Preserve US physical positions for upgrades until the user opts in. Default new installs to Automatic for verified sources. Do not change macOS input sources. Show a concise explanation for unsupported or ambiguous sources, with a manual US option.

In Automatic, resolve the selected input source locally on launch, source change and wake. Match exact verified source identifiers. Do not infer layout from language, region or hardware alone. Resolve both the Windows input and native destination from the same immutable mapping. Preserve physical arrows, navigation and function keys. Account for Shift required to produce a symbol separately from Shift used by a shortcut.

- Publish the new mapping, app plan, labels, search aliases and conflict checks together. During a change, pass new presses through until ready. Pair releases with the original action and suppress stale repeats.
- Preserve stable rule IDs and existing physical overrides, including Quick Pause. Identify physical overrides in the editor and preview their effective keys. Never silently migrate or erase them. Reject collisions with Quick Pause or another enabled input.
- For unknown sources, dead keys, ambiguous outputs, input methods or incomplete mappings, pass affected shortcuts through and explain unavailable rows. Keep the menu pause and the existing physical Quick Pause chord available in eligible apps. Never learn mappings from typing.
- Maintain the shared opaque list background and matching primary searches. Command-F focuses the pane’s primary search. Application-specific filtering remains separate. Keep the same table frame, row alignment, filters and scroll position when switching between Inherit and Custom. Display mode guidance in the footer without inserting or removing rows. No new navigation pane, permission or background service.

### Storage and shortcut safety

Keep the existing version 2 configuration readable by 0.5.2. Store layout preference separately and clear it on Restore All Defaults. An existing configuration without this preference starts in US physical mode. A fresh installation starts in Automatic. Recheck the downgrade and upgrade path after editing a profile on either version.

Rule IDs currently include the US input key code and modifiers. Generate IDs from the unchanged base catalog before layout resolution. For example, Undo keeps `editing.6.1` even where the physical Z moves. Resolve per-app output variants and overrides before validating the final destination. Apply the same resolution to shortcut search, preview and conflict detection.

Check restricted destinations again against the actual logical key after resolving custom physical targets. A previously safe Command+A position could produce Command+Q on AZERTY. If validation fails, keep the stored override, suspend that mapping and show the reason. Never substitute Quit or another destructive action. Include regression fixtures for prohibited destinations, duplicate resolved inputs, dormant overrides and recovery after switching back.

### Layout validation

| Candidate | Required cases in addition to shared tests |
|---|---|
| US and ABC baseline | All current mappings, migration, custom targets and restore defaults |
| British QWERTY | ISO punctuation, brackets, zoom and Shift combinations |
| German QWERTZ | Undo and redo on Z and Y, alternate redo, brackets and zoom |
| French AZERTY | A/Q, W/Z, shifted number row, tab selection, zoom and dead keys |

Test the exact input source and keyboard combination before claiming support. Exercise each in TextEdit, Finder and Safari, plus Chrome and Firefox when available. Record unsupported combinations explicitly. Use fixture tests for resolution and physical tests for real app behavior. A source switch on US hardware alone does not validate ISO hardware.

## 4. Regression and release checklist

- Verify copy/paste once, native Command shortcuts, navigation repeats, file rename and Trash safeguards, Secure Input, rapid app switches, excluded apps and custom overrides.
- Verify app launch and quit while Applications is open, menu profile changes, Discord discovery, saved profiles after relaunch, searches and resets in both appearances.
- Check 5, 15 and 60-minute pauses, wake past a deadline, early resume, Keep Paused, Quick Pause, trust changes, tap recovery, login and hidden-icon reopen.
- Run Scripts/test.sh and Scripts/render.sh. Verify the signed bundle, archive contents and single-instance behavior. Record failed or untested cases with the measurements in COMPATIBILITY.md. Preserve a working 0.5.2 rollback and test that it can still read saved settings.
- Keep update checks manual and unavailable until a release URL is configured. No automatic downloads, telemetry, per-device profiles, arbitrary macros or public release in this scope.
