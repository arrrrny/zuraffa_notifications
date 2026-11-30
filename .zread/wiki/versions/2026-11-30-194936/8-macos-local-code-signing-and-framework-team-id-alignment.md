`flutter build macos --release` produces a bundle that **looks** correctly signed and dies before `main()` ever runs. The Runner binary carries a development-team signature, every embedded framework under `Contents/Frameworks/` still carries the ad-hoc signature the Flutter tool stamped at embed time, and `dyld` refuses to map non-platform code with a different Team ID into a team-signed process. This page documents the two remediation surfaces the repository ships for that failure — a manual re-sign script for a locally built `.app`, and an in-build Xcode phase that fixes the bundle as part of every build — together with the static regression test that pins the phase's existence, content, and ordering.

Sources: [sign_local.sh](example/scripts/sign_local.sh#L1-L9), [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L5-L17)

## The Failure: A Team-ID Split Inside One Bundle

The abort is a **signature-topology** problem, not a signing-validity problem. `codesign` considers each nested framework a separate signing subject, and `dyld` enforces that a process may only map code whose Team ID matches its own — with the sole exemption for platform code shipped by Apple. `FlutterMacOS.framework` is not platform code, so an ad-hoc nested signature (Team ID absent) mapped into a team-signed Runner (Team ID present) is rejected at launch with `mapping process and mapped file (non-platform) have different Team IDs`. The observable symptom is an immediate crash with no Dart stack trace, which is why the failure reads as "the app is broken" rather than "the bundle is mis-signed".

```mermaid
sequenceDiagram
    participant KF as flutter build macos
    participant XCB as Xcode (Runner target)
    participant DY as dyld
    KF->>XCB: macos_assemble.sh embed
    XCB-->>KF: FlutterMacOS.framework (ad-hoc sig)
    KF->>XCB: codesign Runner (team J82RRB32HT)
    Note over XCB: nested frameworks untouched
    DY->>DY: map Runner (team) + framework (ad-hoc)
    DY--xKF: abort: different Team IDs
```

Sources: [sign_local.sh](example/scripts/sign_local.sh#L4-L9), [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L5-L11)

## Root Cause: The Embed Phase Does Not Re-Sign

The Flutter tool re-signs embedded frameworks **only** when `EXPANDED_CODE_SIGN_IDENTITY` is resolvable inside its own embed phase. When that variable is empty at embed time, the frameworks are left exactly as the tool produced them, and the subsequent bundle-level `codesign` — which is what applies the development team — never descends into `Contents/Frameworks/`. The repository's answer is therefore not "sign harder" but "add a phase that runs **after** the embed phase and signs the nested code with the build's own expanded identity", so the framework and the bundle end up carrying one team signature by construction rather than by luck of variable resolution.

Sources: [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L12-L17), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L343-L361)

## Two Remediation Surfaces

The repository deliberately ships **two** implementations of the same fix, because the failure has two distinct entry points: an operator who already has a built `.app` on disk, and the build graph itself. They share an algorithm — sign every `*.framework` and `*.dylib` under `Contents/Frameworks`, then sign the bundle with the runner entitlements — but differ in where the signing identity comes from and how the entitlements path is resolved.

| Dimension | `example/scripts/sign_local.sh` | In-build `Re-sign Embedded Frameworks` phase |
|---|---|---|
| Invocation | Manual, after `flutter build macos` | Automatic, inside the Runner target |
| Identity source | Hard-coded literal `Apple Development: Ahmet Tok (J82RRB32HT)` | `${EXPANDED_CODE_SIGN_IDENTITY}` from the build |
| Ad-hoc builds | Not handled — always signs with the literal | Self-skips when the identity is empty |
| Entitlements | Fixed relative path `macos/Runner/Release.entitlements` | Three-way resolution: empty / absolute / `$SRCROOT`-relative |
| Empty glob strategy | `[[ -e "$item" ]] || continue` | `shopt -s nullglob` |
| Verification | `codesign -dv "$APP" \| head -6` | Echo confirmation line |
| Hardened runtime | `--options runtime` | `--options runtime` |

Sources: [sign_local.sh](example/scripts/sign_local.sh#L13-L23), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L360-L360)

The **literal identity pin** in the manual script is the sharpest contrast. It makes the script reproducible for one developer's keychain and silently wrong for anyone else's — a trade the repository accepts because the script is an operator escape hatch, while the in-build phase must be identity-agnostic to survive CI and any other contributor's machine.

Sources: [sign_local.sh](example/scripts/sign_local.sh#L13-L14), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L360-L360)

## The Manual Path: `sign_local.sh`

The script is four moves long: `cd` to the example root, iterate the nested frameworks and dylibs, sign the bundle with the sandbox entitlements, then print the bundle's signing metadata so the operator can confirm the team landed. The `set -euo pipefail` header means a single failed `codesign` aborts the run rather than leaving a half-signed bundle that would fail at launch with a much less obvious error.

```mermaid
flowchart LR
    A["cd example/"] --> B["IDENTITY = literal<br/>APP = build/.../example.app"]
    B --> C{"Contents/Frameworks<br/>entries exist?"}
    C -->|"*.framework / *.dylib"| D["codesign --force<br/>--options runtime"]
    D --> C
    C -->|"none left"| E["codesign bundle with<br/>Release.entitlements"]
    E --> F["codesign -dv \| head -6"]
```

Sources: [sign_local.sh](example/scripts/sign_local.sh#L10-L23)

Note the path assumption: `APP` is relative to `example/`, and the entitlements path is passed relative to the same directory. Running the script from any other working directory is safe (the `cd` is anchored to the script's own location), but the hard-coded `IDENTITY` is not portable across keychains.

Sources: [sign_local.sh](example/scripts/sign_local.sh#L11-L21)

## The In-Build Path: A Real `PBXShellScriptBuildPhase`

The in-build fix is a first-class object in the Xcode project, not a post-processing hook. It is declared as `7CABEC31472F486F80B83FF6 /* Re-sign Embedded Frameworks */`, uses `/bin/bash` as its `shellPath`, and sets `alwaysOutOfDate = 1` so Xcode never caches it against declared inputs — a necessity, since the phase declares no `inputPaths` and its real input (the embedded frameworks) is produced by a different phase.

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L343-L361)

The script body is the in-build twin of `sign_local.sh` with three hardening differences. It reads the identity from `${EXPANDED_CODE_SIGN_IDENTITY:-}` and **exits 0 with a printed reason** when that is empty, so an ad-hoc `CODE_SIGN_IDENTITY = "-"` build is a no-op rather than a failure. It uses `shopt -s nullglob` so an absent `Contents/Frameworks` yields zero iterations instead of one bogus literal-glob signing attempt. And it resolves `CODE_SIGN_ENTITLEMENTS` through a `case` statement, because that build setting may be empty, absolute, or relative to `SRCROOT` depending on configuration.

| `CODE_SIGN_ENTITLEMENTS` value | Resolution | `codesign` invocation |
|---|---|---|
| empty | No entitlements applied | `--force --options runtime --sign "$IDENTITY" -- "$APP"` |
| absolute (`/…`) | Used verbatim | `… --entitlements "$ENTITLEMENTS" -- "$APP"` |
| relative (`Runner/…`) | Prefixed with `$SRCROOT` | `… --entitlements "$SRCROOT/$ENTITLEMENTS" -- "$APP"` |

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L360-L360), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L660-L660)

That three-way branch is what lets the same phase serve the Debug configuration (`Runner/DebugProfile.entitlements`), the Release configuration (`Runner/Release.entitlements`), and the Profile configuration (`Runner/DebugProfile.entitlements`) without any per-configuration duplication.

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L508-L508), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L640-L640), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L660-L660)

The phase also depends on a project-level setting that is easy to overlook: `ENABLE_USER_SCRIPT_SANDBOXING = NO` is set in all three configurations. A sandboxed script phase cannot write into `$BUILT_PRODUCTS_DIR`, which is precisely where this phase re-signs the frameworks and the bundle.

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L486-L486), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L562-L562), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L618-L618)

## Build-Phase Ordering Is the Actual Contract

A re-sign phase that runs **before** the embed phase signs frameworks that do not exist yet, and the bundle still ships ad-hoc nested code — the build succeeds and the app still aborts. Ordering is therefore the load-bearing property, and the Runner target's `buildPhases` list encodes it explicitly: `Sources` → `Frameworks` → `Resources` → `Bundle Framework` → `ShellScript` (the Flutter embed, id `3399D490228B24CF009A79C7`) → `Re-sign Embedded Frameworks`.

```mermaid
flowchart TD
    S["33CC10E9 Sources"] --> F["33CC10EA Frameworks"]
    F --> R["33CC10EB Resources"]
    R --> B["33CC110E Bundle Framework<br/>(dstSubfolderSpec 10)"]
    B --> E["3399D490 macos_assemble.sh embed"]
    E --> G["7CABEC31 Re-sign Embedded Frameworks"]
    G --> OUT["example.app<br/>(one team signature)"]
```

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L207-L217), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L51-L60), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L305-L322)

The `Bundle Framework` copy phase (`dstSubfolderSpec = 10`, i.e. `Contents/Frameworks`) is what populates the directory the re-sign phase iterates — which is why the phase must come after *both* the copy and the embed, and why the test below anchors on the embed phase id rather than on the copy phase.

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L51-L60), [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L74-L92)

## The Regression Test: Static Pins, No Xcode Required

`test/example_macos_signing_test.dart` reads `example/macos/Runner.xcodeproj/project.pbxproj` **as text** and asserts structural properties with regular expressions. This is the same philosophy the repository applies to its shell gates: the artifact under test cannot be executed cheaply (it needs a full Xcode build and a keychain), so the test extracts the committed source and pins the exact patterns the fix mandates. The parser pulls every `PBXShellScriptBuildPhase`-shaped block out of the pbxproj, keeps those with a non-empty `shellScript`, and separately extracts the Runner target's `buildPhases` list by anchoring on the target's own object id.

Sources: [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L1-L17), [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L19-L53)

| Test | What it pins | Failure it prevents |
|---|---|---|
| Runner embeds FlutterMacOS via the flutter tool embed phase | A phase containing `macos_assemble.sh embed` exists | The embed phase was renamed or removed, silently disabling the anchor |
| A re-sign phase runs after the embed phase | A `codesign` + `EXPANDED_CODE_SIGN_IDENTITY` phase exists, does **not** contain `macos_assemble.sh`, and its index in `buildPhases` is **greater** than the embed index | The fix exists but is ordered too early — build green, app still aborts |
| The re-sign phase covers nested frameworks, dylibs and the bundle | The joined script text contains `Contents/Frameworks`, `*.framework`, `*.dylib`, and `CODE_SIGN_ENTITLEMENTS` | A partial fix that signs frameworks but ships the bundle without its sandbox entitlements |

Sources: [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L55-L117)

Two details in the ordering test deserve emphasis. First, the anchor id `3399D490228B24CF009A79C7` is asserted to be **present** before any comparison is made; without that guard, `indexOf` returning `-1` would degrade the ordering check to `greaterThan(-1)`, which passes for a phase placed anywhere at all. Second, the re-sign phase is identified by exclusion — it must mention `codesign` and `EXPANDED_CODE_SIGN_IDENTITY` but must **not** mention `macos_assemble.sh` — so the Flutter embed phase itself can never be mistaken for the fix.

Sources: [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L74-L92), [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L95-L101)

## Entitlements: What the Bundle Actually Gets

The re-sign is not only about Team IDs; the bundle-level `codesign` is also the moment the sandbox entitlements are (re)applied. The two entitlement files differ in exactly the ways a sandboxed Flutter app needs, and the choice between them is driven by the configuration's `CODE_SIGN_ENTITLEMENTS` setting rather than by the script.

| Entitlement | `Release.entitlements` | `DebugProfile.entitlements` |
|---|---|---|
| `com.apple.security.app-sandbox` | `true` | `true` |
| `com.apple.security.cs.allow-jit` | — | `true` |
| `com.apple.security.network.server` | — | `true` |

Sources: [Release.entitlements](example/macos/Runner/Release.entitlements#L4-L7), [DebugProfile.entitlements](example/macos/Runner/DebugProfile.entitlements#L4-L11)

Because the in-build phase reads `CODE_SIGN_ENTITLEMENTS` from the build environment, the Debug and Profile configurations re-sign with `DebugProfile.entitlements` (JIT + local network server, required by the Flutter debug harness) while Release re-signs with the plain sandbox — with no conditional logic in the phase itself.

Sources: [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L640-L640), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L660-L660), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L508-L508)

## Verifying and Troubleshooting

Verification is deliberately cheap: `codesign -dv` on the bundle prints the identity, the Team ID, and the entitlements, and `head -6` keeps the output to the lines that matter. If the Team ID line is absent, the bundle was signed ad-hoc and the re-sign did not run — check that `EXPANDED_CODE_SIGN_IDENTITY` was non-empty at build time and that the `Re-sign Embedded Frameworks` phase is still last in the Runner target.

Sources: [sign_local.sh](example/scripts/sign_local.sh#L23-L23)

| Symptom | Likely cause | Check |
|---|---|---|
| `different Team IDs` at launch | Nested frameworks still ad-hoc | `codesign -dv example.app/Contents/Frameworks/FlutterMacOS.framework` |
| Re-sign phase "skipped: no expanded identity" | Ad-hoc build (`CODE_SIGN_IDENTITY = "-"`) | Build with a real identity, or accept the ad-hoc bundle |
| Build succeeds, app still aborts | Phase ordered before the embed phase | `dart test test/example_macos_signing_test.dart` |
| Entitlements missing after re-sign | `CODE_SIGN_ENTITLEMENTS` empty at build time | Confirm the configuration's setting; the phase then signs without entitlements |
| Script phase cannot write the bundle | User script sandboxing enabled | `ENABLE_USER_SCRIPT_SANDBOXING = NO` in the configuration |

Sources: [example_macos_signing_test.dart](test/example_macos_signing_test.dart#L59-L93), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L486-L486), [project.pbxproj](example/macos/Runner.xcodeproj/project.pbxproj#L360-L360)

A note on scope, because the repository contains a second macOS test whose name invites conflation: `test/unit/macos_identity_cast_test.dart` concerns **notification identity strings** (`Optional(<id>)` poisoning of method-channel arguments, issue #26), not code-signing identity. It has no bearing on Team IDs and is documented with the Apple native implementation, not here.

Sources: [macos_identity_cast_test.dart](test/unit/macos_identity_cast_test.dart#L1-L18)

## Where to Go Next

The signing fix is only observable end-to-end through a running example app, so the practical companion is [Running the Cross-Platform Example Application](6-running-the-cross-platform-example-application), which covers the self-test launch path that exercises the native stack headlessly. For the gate that replays CI locally and the compile gate that builds this same macOS target before any publish, continue to [Local CI Execution and Pre-Publish Compile Verification](7-local-ci-execution-and-pre-publish-compile-verification). To understand why the re-sign phase must coexist with the Flutter embed phase rather than replace it, read [Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence), and for the wire contract whose identity strings must never be interpolated, see [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec).