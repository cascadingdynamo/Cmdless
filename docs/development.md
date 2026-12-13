# Building and maintaining Cmdless

[Overview](../README.md) · [Architecture](architecture.md) · [Open issues](https://github.com/cascadingdynamo/Cmdless/issues)

## Local build

Use a Mac with a current Swift toolchain and macOS SDK. The deployment target is macOS 13. The project has no third-party package dependencies. Run these commands from the repository root.

```sh
Scripts/test.sh
Scripts/render.sh
Scripts/build.sh
Scripts/verify.sh
```

The optimized build targets the host architecture. Version and build number come from Info.plist. For 1.0.0 on Apple silicon, the outputs are `build/1.0.0/Cmdless.app` and `build/Cmdless-1.0.0-arm64.zip`. Quit an older copy before launching the new one. Local builds are ad-hoc signed and can require fresh Accessibility permission.

## Regression checks

| Command | Coverage |
| --- | --- |
| `Scripts/test.sh` | Synthetic copy and paste, rule resolution, settings migration, pause deadlines, update parsing and keyboard layout fixtures |
| `Scripts/render.sh` | Offscreen Settings in light and dark appearances, both scrollbar modes, update control bounds, profile discovery and recovery |
| `Scripts/verify.sh` | ZIP integrity, extracted signature, version metadata, resources and executable comparison |
| `Scripts/benchmark.sh` | Synthetic callback behavior and latency. Use a non-Finder foreground app with Secure Input off and modifiers released |
| `Scripts/cycles.sh 60` | Twenty offscreen Settings cycles with a settling interval at cycles 5 and 20 |
| `Scripts/replay.sh /path/to/baseline.zip` | Optional comparison against a trusted 0.5.4 source archive containing Sources/Engine.swift and Sources/Rules.swift at its root |

GitHub Actions runs the first three checks and builds the app on macOS. The tests do not need permission to control other apps. A CI run cannot confirm physical keyboard behavior or spoken VoiceOver output. Use [GitHub Issues](https://github.com/cascadingdynamo/Cmdless/issues) for the manual test cases. Report the OS, app, input source, keyboard type and expected versus observed behavior. Use disposable text.

## Measure resource use

Use an optimized build. Keep the foreground app, power mode and input source fixed. Record whether Settings has been opened, whether Spotlight is enabled and whether the tap should be active. Let the process settle before sampling.

```sh
swift Scripts/Measure.swift "$(pgrep -x Cmdless)" 300
```

Compare three runs per scenario. Report the median physical footprint, RSS, percentage of one CPU core and enabled tap samples separately. RSS includes shared pages. Compare fresh launches with fresh launches. Test Settings lifecycle separately before attributing retained memory to the event monitor.

## Release process

1. Update CFBundleShortVersionString and increment CFBundleVersion. Include CmdlessPreview only for numbered prereleases.
2. Run the local checks, inspect the extracted app, and wait for CI on the exact commit. Use a tag such as `v1.0.0`. Upload the verified archive and identify its architecture and signing status.
3. After publishing, check the live update path with the packaged Info.plist. This is a separate network test.

```sh
swiftc Sources/Updates.swift Tests/ReleaseCheck.swift -o build/release-check
build/release-check build/1.0.0/Cmdless.app/Contents/Info.plist
```

Pass the previous app’s Info.plist as a second argument to verify the upgrade path as well.

### Optional Developer ID distribution

For a signed release, set `DEVELOPER_ID` to the full Developer ID Application certificate name and `NOTARY_PROFILE` to the notarytool Keychain profile name on a trusted Mac. Keep credentials out of the repository and pull request workflows.

Use `Scripts/distribute.sh --first-signed-release` once. For subsequent releases pass the previous signed app path instead. The script compares both [designated requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements), submits to Apple, staples the ticket and checks Gatekeeper. Use the resulting ZIP directly under `build/distribution/`. Test consent retention with a real upgrade before claiming support.
