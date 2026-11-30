The `example/` directory is a complete, runnable Flutter application that exercises every capability of `zuraffa_notifications` on real hardware — permission requests, immediate and scheduled alerts, cancellation, pending-list introspection, and OS quick-reply actions. This page walks a first-time developer from a clean checkout to a running app on Android, iOS, or macOS, explains what each on-screen button actually triggers, and documents the headless self-test path used to verify the native stack without touching the UI. It is the practical companion to the workflow pages; the deeper "why" behind the wiring lives in the architecture chapters.

Sources: [main.dart](example/lib/main.dart#L10-L23) [pubspec.yaml](example/pubspec.yaml#L1-L27)

## What You Need Before You Start

The example is a standard Flutter `app` project (its `.metadata` declares `project_type: app`) that has been generated for **Android, iOS, and macOS** simultaneously, so a single checkout runs on all three. Before launching anything you need the Flutter SDK pinned to the same `^3.11.0` Dart constraint the package declares, plus the native toolchain for whichever platform you target — Android SDK for Android, Xcode with a signing identity for iOS/macOS. Dependencies are resolved exactly like any Flutter project: `cd example && flutter pub get`.

The example intentionally pulls the federated sibling packages as normal dependencies so the native plugins are present in the build graph. Note the explicit `dependency_overrides` on `xml: 7.1.0`, which the root package shares to keep the fleet's transitive graph resolvable.

| Dependency | Role in the example |
|---|---|
| `zuraffa_notifications` | The facade (`NotificationService`) the UI calls |
| `zuraffa_permissions` (+ platform interface) | Permission gate behind `ensurePermission()` |
| `zuraffa_notifications_platform_interface` | `MethodChannelZuraffaNotifications` tap stream |
| `zuraffa_notifications_macos` / `zuraffa_permissions_macos` | Native macOS adapters registered explicitly at startup |

Sources: [.metadata](example/.metadata#L6-L27) [pubspec.yaml](example/pubspec.yaml#L6-L27) [pubspec.yaml](pubspec.yaml#L8-L26)

## Project Layout at a Glance

The example mirrors a real cross-platform Flutter app: shared Dart UI in `lib/`, and one native host project per platform. Only the platforms listed in `.metadata` (root, android, ios, macos) are wired — there is no `windows/` or `web/` target, so run against a device or simulator for one of those three.

```text
example/
├── lib/main.dart              # App entry, adapter registration, UI
├── pubspec.yaml               # Depends on the federated packages
├── android/                   # Kotlin host (applicationId com.example.example)
├── ios/                       # UIKit host (FlutterImplicitEngineDelegate)
├── macos/                     # AppKit host (sandboxed FlutterAppDelegate)
├── scripts/sign_local.sh      # macOS re-sign workaround (see page 8)
└── test/widget_test.dart      # Smoke test with mocked channels
```

Sources: [.metadata](example/.metadata#L13-L27) [build.gradle.kts](example/android/app/build.gradle.kts#L7-L30) [AppDelegate.swift](example/ios/Runner/AppDelegate.swift#L4-L16)

## First-Run Flow

The startup sequence is deliberately explicit because the comment in `main()` calls out a real Flutter quirk: `dartPluginClass` auto-registration does not always fire for path-overridden plugins, so the example registers the macOS adapters by hand and then wires tap forwarding after the binding is ready. Understanding this order matters when you adapt the example into your own app.

```mermaid
flowchart TD
    A["flutter run -d <device>"] --> B["main() starts"]
    B --> C["WidgetsFlutterBinding.ensureInitialized()"]
    C --> D["ZuraffaNotificationsMacOS.registerWith()"]
    D --> E["ZuraffaPermissionsMacOS.registerWith()"]
    E --> F["MethodChannelZuraffaNotifications.listenForTaps()"]
    F --> G["runApp(NotifExampleApp)"]
    G --> H["First frame rendered"]
    H --> I["postFrameCallback -> _requestPermission()"]
    I --> J{"Permission granted?"}
    J -- yes --> K["Buttons send / schedule alerts"]
    J -- no --> L["Status shows DENIED; route to settings"]
```

The very first thing the running app does is request notification permission automatically via a post-frame callback, so you will see the OS permission prompt appear immediately on launch. If you grant it, the status line reads `Permission GRANTED` and the send buttons work; if you deny it, delivery is gated and the status reflects `DENIED`.

Sources: [main.dart](example/lib/main.dart#L10-L23) [main.dart](example/lib/main.dart#L111-L116) [main.dart](example/lib/main.dart#L64-L70)

## The On-Screen Buttons and What They Call

Every button is a thin wrapper over one `NotificationService` method, which makes the example a live reference for the core API. Press them in the order below to see the full lifecycle — permission, deliver, schedule, introspect, cancel.

| Button | Handler | Underlying call | What you should observe |
|---|---|---|---|
| **Request Permission** | `_requestPermission` | `notifications.ensurePermission()` | Status flips to GRANTED / DENIED |
| **Check Status** | `_checkStatus` | `notifications.permissions.check('notifications')` | Status prints the current OS state |
| **Send Now** | `_showNotification` | `notifications.showNow(...)` | An immediate alert with an incrementing counter |
| **Schedule +5s** | `_showScheduled` | `notifications.showScheduled(..., scheduledAt:)` | An alert fires ~5 seconds later |
| **Cancel All** | `_cancelAll` | `notifications.cancelAll()` | Status confirms all pending cleared |
| **List Pending** | `_listPending` | `notifications.pending()` | Status lists pending notification IDs |

The "Send Now" and "Schedule +5s" handlers both flip the status line to `Blocked (no permission)` when the gate returns false, which is the intended signal that you must grant permission first — a useful demonstration of the permission-gating contract.

Sources: [main.dart](example/lib/main.dart#L78-L109) [main.dart](example/lib/main.dart#L128-L157)

## Platform-Specific Notes

The same Dart code runs everywhere, but each host project carries a few settings worth knowing before you build. On **Android**, the app uses `applicationId com.example.example`, Java 17, and — importantly — the release build is signed with the debug keys so `flutter run --release` works out of the box without a keystore. On **iOS**, the `AppDelegate` conforms to `FlutterImplicitEngineDelegate` and registers plugins once the implicit engine initializes; notification permission needs no `Info.plist` usage-description string. On **macOS**, the app is sandboxed: `Release.entitlements` enables `app-sandbox`, while `DebugProfile.entitlements` additionally grants `allow-jit` and `network.server` for the debug/profile run.

| Platform | Host detail | Source |
|---|---|---|
| Android | `applicationId com.example.example`, Java 17, debug-signed release | [build.gradle.kts](example/android/app/build.gradle.kts#L7-L38) |
| iOS | `FlutterImplicitEngineDelegate`, plugin registration on engine init | [AppDelegate.swift](example/ios/Runner/AppDelegate.swift#L4-L16) |
| macOS | Sandboxed; debug adds JIT + network server | [Release.entitlements](example/macos/Runner/Release.entitlements#L4-L7) |

A macOS-specific launch abort (issue #7) can occur when the Runner binary is team-signed but the embedded `FlutterMacOS.framework` keeps an ad-hoc signature; the repo ships `example/scripts/sign_local.sh` to re-sign nested frameworks before the bundle. That signing workflow is covered in depth in [macOS Local Code Signing and Framework Team-ID Alignment](8-macos-local-code-signing-and-framework-team-id-alignment).

Sources: [build.gradle.kts](example/android/app/build.gradle.kts#L17-L38) [Info.plist](example/ios/Runner/Info.plist#L1-L28) [DebugProfile.entitlements](example/macos/Runner/DebugProfile.entitlements#L4-L11) [sign_local.sh](example/scripts/sign_local.sh#L1-L23)

## Headless Self-Test for End-to-End Verification

When you want to confirm the native stack works without clicking anything — for an agent, a script, or a quick sanity check — launch with the `ZURAFFA_NOTIF_SELFTEST=1` environment variable. Three seconds after launch the app sends a real notification through `NotificationService.showNow` and prints the result to the debug log. Because the flag is read via `Platform.environment`, it is most reliable on the macOS desktop target where the process environment is inherited directly.

```bash
cd example
ZURAFFA_NOTIF_SELFTEST=1 flutter run -d macos
# look for: [NotifExample] selftest send result: true
```

Sources: [main.dart](example/lib/main.dart#L19-L35)

## Verifying the UI Without a Device

If you only want to confirm the app builds and its home surface renders correctly, the example ships a widget smoke test. It mocks the `zuraffa_permissions` and `zuraffa_notifications` method channels so no native plugin is required, then asserts the title and the primary action buttons are present. Run it exactly like any Flutter test:

```bash
cd example
flutter test test/widget_test.dart
```

Sources: [widget_test.dart](example/test/widget_test.dart#L1-L34)

## Troubleshooting Quick Reference

| Symptom | Likely cause | Fix |
|---|---|---|
| Buttons show `Blocked (no permission)` | Permission not granted | Tap **Request Permission**, accept the OS prompt |
| macOS app aborts at launch with a Team ID error | Frameworks not re-signed | Run `scripts/sign_local.sh` (see page 8) |
| Plugins missing / no native calls | Auto-registration skipped for path overrides | Keep the explicit `registerWith()` calls in `main()` |
| `flutter pub get` fails on `xml` | Transitive version clash | The `dependency_overrides: xml: 7.1.0` pin resolves it |
| Self-test prints nothing | Env var not inherited by the process | Run on macOS target with the flag set inline |

Sources: [main.dart](example/lib/main.dart#L10-L23) [sign_local.sh](example/scripts/sign_local.sh#L4-L21) [pubspec.yaml](example/pubspec.yaml#L24-L25)

## Where to Go Next

Now that the app is running, connect what you saw on screen to the underlying workflows and the machinery that makes them work. To reproduce the button behaviors in your own code, read [Requesting Permissions and Sending Immediate or Scheduled Alerts](3-requesting-permissions-and-sending-immediate-or-scheduled-alerts) and [Adding Action Buttons and OS Quick-Reply Text Inputs](4-adding-action-buttons-and-os-quick-reply-text-inputs). To verify the package itself rather than the demo, continue to [Local CI Execution and Pre-Publish Compile Verification](7-local-ci-execution-and-pre-publish-compile-verification), and for the macOS launch-abort fix in full, see [macOS Local Code Signing and Framework Team-ID Alignment](8-macos-local-code-signing-and-framework-team-id-alignment).