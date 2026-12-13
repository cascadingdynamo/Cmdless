# Cmdless 0.5.4 performance and regression notes

## What changed

- An upgrade that needs Accessibility approval can start in the menu bar. First launch and hidden-icon recovery still open Settings. The menu offers Allow Accessibility when permission is missing.
- Ordinary key presses without a translation skip the foreground ownership query outside Finder. A release with no held translation returns immediately. Translations and repeats still check foreground ownership, and held releases retain their original mappings.
- The engine reuses the unknown-focus rules until activation or a settings change. Periodic checks share in-flight focus requests. An unobserved app giving three consecutive unknown results drops from four probes per second to one until a known result arrives. This can delay recovery of focus-dependent shortcuts in that app by up to another polling interval. The existing stale-focus cutoff, protected-input checks and Finder timing remain in force.
- Settings loads the login status and edit menu on demand. Application rows request their icons as needed. On close, the app explicitly detaches the hosting controller.

## Same-machine observations

Apple silicon, macOS 27.2.1, optimized arm64 builds. Each row is one minute of desktop use, sampled once per second including both endpoints. The tap was enabled at all 61 samples in each row. CPU is process CPU seconds divided by elapsed time, as a percentage of one core. Memory columns are medians. RSS includes shared pages.

| Build and condition | CPU | Physical footprint | RSS |
|---|---:|---:|---:|
| 0.5.3, existing session after Settings | 0.311% | 59.83 MiB | 142.12 MiB |
| 0.5.4, after renewal without opening Cmdless Settings | 0.117% | 25.19 MiB | 89.36 MiB |
| 0.5.3, fresh launch with existing permission | 0.086% | 16.30 MiB | 76.23 MiB |
| 0.5.4, fresh launch with existing permission | 0.069% | 14.95 MiB | 67.83 MiB |

Fresh launch is the closest comparison. Both fresh runs began about 15 seconds after launch. CPU was 0.010 seconds lower over a minute, a 20% relative difference with a small absolute margin. Physical footprint was 1.35 MiB lower (8%). Desktop use was uncontrolled, and these short observations do not establish statistical significance or meet the full 0.6.0 validation protocol. An earlier 0.5.3 session measured 0.166% CPU with profiling overlapping and was excluded. The first two rows illustrate different Settings histories. Do not interpret them as a like-for-like code speedup.

One-sixth of the fresh 0.5.3 measurements would be roughly 0.014% CPU and 2.72 MiB of physical memory. This build did not achieve that. No other implementation was available to benchmark on the same machine.

## Reproduce the checks

- Run `Scripts/test.sh` for rule and input state checks, synthetic copy/paste and a shortened timed pause. 566 checks passed, including cadence recovery and preserving Finder polling.
- Run `Scripts/benchmark.sh` in a normal desktop session with a non-Finder app active and Secure Input off. 21 additional callback cases passed. The synthetic test constructs events in memory and uses an editing plan. It does not post events, install a tap or collect actual typing. In one pair of runs, p99 miss time was 125 ns on 0.5.3 and 84 ns on 0.5.4, with 125 ns for matches on both. A repeat measured 125 ns for misses on 0.5.4, too. The timer itself measured 42 ns at p99. Do not infer a consistent speedup from these nanosecond differences.
- Run `Scripts/replay.sh` with a trusted 0.5.3 source ZIP as the argument. It compiled the previous and current Engine and Rules against the same deterministic stream. All 100,000 generated decisions matched, including paired releases, changing modifiers, disabled profiles, protected focus and activation changes. This compares rule and engine behavior. It does not exercise the live focus observer.
- Run `Scripts/render.sh` for offscreen rendering. The light and dark UI checks passed with traditional and overlay scrollbars, including Discord detection on this Mac, menu profile changes, matching search fields, stable table width and equal Inherit and Custom table bounds.
- Run `Scripts/cycles.sh 60` to exercise all four panes 20 times offscreen and wait 60 seconds after cycles 5 and 20. With real application icons, physical footprint was 52.06 MiB after cycle 5 and 51.06 MiB after cycle 20. Both checkpoints showed zero retained test windows or hosting controllers. This uses a preview model and a real hosting controller. It does not measure the entire live menu process.
- Use `swift Scripts/Measure.swift "$(pgrep -x Cmdless)" 60` to reproduce the one-minute sampling method. Separate the runs by foreground app, settings history and permission state.

## Remaining verification

Physical keyboard behavior, real app switching, Finder focus changes, sleep/wake and permission revocation still need live regression testing. The proposed per-app five-minute idle trials remain open. No sign-in, telemetry or background update checks were added.
