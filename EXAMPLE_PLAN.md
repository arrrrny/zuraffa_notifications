---
schema_version: 1
repo: arrrrny/zuraffa_notifications
layout: federated-plugin
primary_package: zuraffa_notifications@8.0.0-dev.66
generated_from_commit: bda87b2
existing_example_status: non-pubdev
packages:
  - name: zuraffa_notifications
    path: packages/zuraffa_notifications
    kind: flutter
    example_dir: packages/zuraffa_notifications/example
    entrypoint: packages/zuraffa_notifications/example/lib/main.dart
  - name: zuraffa_notifications_platform_interface
    path: packages/zuraffa_notifications_platform_interface
    kind: dart
    example_dir: packages/zuraffa_notifications_platform_interface/example
    entrypoint: packages/zuraffa_notifications_platform_interface/example/bin/zuraffa_notifications_platform_interface_example.dart
  - name: zuraffa_notifications_android
    path: packages/zuraffa_notifications_android
    kind: flutter
    example_dir: packages/zuraffa_notifications_android/example
    entrypoint: packages/zuraffa_notifications_android/example/test/example_verification_test.dart
  - name: zuraffa_notifications_ios
    path: packages/zuraffa_notifications_ios
    kind: flutter
    example_dir: packages/zuraffa_notifications_ios/example
    entrypoint: packages/zuraffa_notifications_ios/example/test/example_verification_test.dart
  - name: zuraffa_notifications_macos
    path: packages/zuraffa_notifications_macos
    kind: flutter
    example_dir: packages/zuraffa_notifications_macos/example
    entrypoint: packages/zuraffa_notifications_macos/example/test/example_verification_test.dart
total_requirements: 10
---

# Example Plan — zuraffa_notifications

## 1. Package Mission, Ecosystem Role & Repo Rules

- **Mission**: Typed local notifications for the Zuraffa ecosystem with permission-gated delivery, a persistent profile-tab inbox (read/unread, monotonic remote reconciliation, delete/delete-all, deeplink tap routing), OS badge synchronization, action buttons with inline text-input quick replies, and fault-tolerant engagement reporting back to Vendure.
- **Ecosystem role**: Federated Flutter plugin workspace (`zuraffa_notifications_workspace`, private root at `.`, version `8.0.0-dev.66`, Dart SDK `^3.11.0`). Dependency direction flows `zuraffa_notifications` (app-facing, endorses `_android`, `_ios`, `_macos` via `default_package`) → OS adapter packages → `zuraffa_notifications_platform_interface` (pure Dart, kernel-only). Depends on `zuraffa_core`, `zuraffa_permissions`, `zorphy`, and `zorphy_annotation`; workspace dev tools include `zuraffa_ci`, `zuraffa_codegen`, `zuraffa_mutation_gate`, and `zuraffa_mutation_test`.
- **Package & barrel inventory**:
  - `zuraffa_notifications` (`packages/zuraffa_notifications`) — barrel: `lib/zuraffa_notifications.dart` (re-exports 11 symbols from `zuraffa_notifications_contract.dart`).
  - `zuraffa_notifications_platform_interface` (`packages/zuraffa_notifications_platform_interface`) — barrels: `lib/zuraffa_notifications_platform_interface.dart`, `lib/zuraffa_notifications_contract.dart`, `lib/testing.dart`.
  - `zuraffa_notifications_android` (`packages/zuraffa_notifications_android`) — barrel: `lib/zuraffa_notifications_android.dart`.
  - `zuraffa_notifications_ios` (`packages/zuraffa_notifications_ios`) — barrel: `lib/zuraffa_notifications_ios.dart`.
  - `zuraffa_notifications_macos` (`packages/zuraffa_notifications_macos`) — barrel: `lib/zuraffa_notifications_macos.dart`.
  - CLI executables: none (`executables: []`, `bin_files: []` across all 5 packages).
- **Mandatory repo rules** (from `AGENTS.md` and `~/.agents/AGENTS.md`):
  - Zorphy/zfa CLI generation rule: entities and value objects (`InboxNotification`, `NotificationRequest`, `ScheduledNotification`) are Zorphy v3 archetypes (`@ZorphyEntity` / `@ZorphyValue`) with `*.zorphy.dart` parts only — scaffold via `zorphy create` / `zfa`, regenerate via `build_runner` / `zorphy build`, never hand-write `$Entity` classes or hand-edit `*.zorphy.dart`.
  - Typed failures & context boundary: every service/port call accepts `ZfaContext` per call and returns `Result<T, AppFailure>`; denied permission surfaces as `PolicyDeniedFailure`; never swallow port failures into `bool` or empty lists.
  - Composition rule: `NotificationsModule implements ZfaModule` (`dependsOn: {'zuraffa_permissions'}`) with explicit constructor injection; no service locator.
  - Test concurrency cap: `flutter test --concurrency=2` and `dart test -j 2` on the shared host.
  - API golden budget: `./scripts/api_check.sh` requires a budget of `>= 600s`; all 5 packages commit `api.txt`.
  - Local CI & misfire rule: stop on first misfire, report to `arrrrny/zuraffa` or `arrrrny/zuraffa_notifications` via `/oracle-create-issue`, record a minimal isolated workaround comment. Work in `/tmp` clones for PRs/issues and let the forklift pool own PR merges.
  - Dependency bump rule: run `dart pub outdated` and file upgrade chores for held constraints before publishing.
  - Spelling rule: GitHub owner is `arrrrny` (exactly four `r`s).

## 2. Current Example Audit & Pub.dev Compliance Gap

> **CRITICAL PUB.DEV DEFECT (misplaced example)**: The only runnable Flutter example (`example/`, 2 Dart files, 227 lines, `zuraffa_notifications_example`) lives at the **workspace root** — NOT inside `packages/zuraffa_notifications/example/`. Pub.dev ignores the workspace root `example/` when publishing `packages/zuraffa_notifications`, so `packages/zuraffa_notifications/example/` currently ships with **0 Dart files** and an 11-line stub `README.md`. Furthermore, the root `example/pubspec.yaml` declares **hosted pub.dev constraints (`^8.0.0-dev.66`) with `pubspec_uses_local_path: false`**, so it does not test the local workspace HEAD unless overridden, and it hardcodes `ZuraffaPermissionsMacOS.registerWith()` while using deprecated `package:flutter/material.dart` (`// ignore: deprecated_member_use`).

| Check | Current State | Required Target | Gap? |
| ----- | ------------- | --------------- | ---- |
| Example directory location | Misplaced at workspace root `example/` (2 Dart files, 227 lines); `packages/zuraffa_notifications/example/` has **0 Dart files** | Pub.dev-discoverable `example/` inside each publishable package under `packages/` | **Yes (Critical)** |
| `example/pubspec.yaml` | Present at root `example/` (`publish_to: none`, hosted `^8.0.0-dev.66`, **`path:` dep: false**); **missing** in all 5 `packages/*/example/` | `publish_to: none` + local `path:` dependency to working copy (or workspace resolution) in each publishable package's `example/` | **Yes** |
| `example/README.md` | Root `example/README.md` is unmodified Flutter starter boilerplate (17 lines); all 5 `packages/*/example/README.md` are 11-line empty stubs | Full feature × surface × assertion table + run commands in every `packages/*/example/README.md` | **Yes** |
| Entrypoint (`lib/main.dart` / `bin/*_example.dart`) | Root `example/lib/main.dart` only; 0 entrypoints inside `packages/*/example/` | Self-verifying runnable demo exiting non-zero on failure inside `packages/zuraffa_notifications/example/` (+ sibling demos/tests) | **Yes** |
| Headless verification test (Flutter/plugins) | Root `example/test/widget_test.dart` only; 0 tests inside `packages/*/example/` | `example/test/example_verification_test.dart` passing under `flutter test --concurrency=2` | **Yes** |
| Primary API coverage | `zuraffa_notifications.dart`: **2 / 29** primary symbols (`NotificationService`, `installNotificationMessenger`); `zuraffa_notifications_platform_interface.dart`: **1 / 21** (`ZuraffaNotificationsPlatform`); `zuraffa_notifications_contract.dart`: **0 / 11**; `testing.dart`: **0 / 2**; OS adapters: **0 / 3** | 100% of primary runtime, contract, adapter, testing, and Zorphy companion symbols | **Yes** |

### Federated Package Audit Table

| Publishable Package | Path | Example Dir | Current Dart Files | Barrels | How Exercised in Plan |
| ------------------- | ---- | ----------- | ------------------ | ------- | --------------------- |
| `zuraffa_notifications` | `packages/zuraffa_notifications` | `packages/zuraffa_notifications/example` | 0 (root `example/` has 2) | `zuraffa_notifications.dart` | Full Flutter app + `example_verification_test.dart` (`REQ-01`, `REQ-06..REQ-10`) |
| `zuraffa_notifications_platform_interface` | `packages/zuraffa_notifications_platform_interface` | `packages/zuraffa_notifications_platform_interface/example` | 0 | `zuraffa_notifications_contract.dart`, `zuraffa_notifications_platform_interface.dart`, `testing.dart` | Pure-Dart runnable script + fake `NotificationMessenger` + conformance subject (`REQ-02..REQ-04`) |
| `zuraffa_notifications_android` | `packages/zuraffa_notifications_android` | `packages/zuraffa_notifications_android/example` | 0 | `zuraffa_notifications_android.dart` | Headless `flutter test` with `TestDefaultBinaryMessengerBinding` on `MethodChannel('zuraffa_notifications')` (`REQ-05`) |
| `zuraffa_notifications_ios` | `packages/zuraffa_notifications_ios` | `packages/zuraffa_notifications_ios/example` | 0 | `zuraffa_notifications_ios.dart` | Headless `flutter test` with `TestDefaultBinaryMessengerBinding` on `MethodChannel('zuraffa_notifications')` (`REQ-05`) |
| `zuraffa_notifications_macos` | `packages/zuraffa_notifications_macos` | `packages/zuraffa_notifications_macos/example` | 0 | `zuraffa_notifications_macos.dart` | Headless `flutter test` with `TestDefaultBinaryMessengerBinding` on `MethodChannel('zuraffa_notifications')` (`REQ-05`) |

## 3. Execution & Verification Harness

Exact commands `package-example-build` must run to bootstrap, analyze, format, and verify every package example offline and deterministically:

```bash
# App-facing primary pub.dev example
cd packages/zuraffa_notifications/example
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart

# Platform interface pure-Dart example (contract, codec, conformance suite)
cd ../../zuraffa_notifications_platform_interface/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_notifications_platform_interface_example.dart

# Endorsed OS adapters (Android / iOS / macOS — fake MethodChannel offline)
for pkg in zuraffa_notifications_android zuraffa_notifications_ios zuraffa_notifications_macos; do
  cd "../../$pkg/example"
  flutter pub get
  dart format --output=none --set-exit-if-changed .
  flutter analyze --fatal-infos
  flutter test --concurrency=2 test/example_verification_test.dart
done
```

- **Exit-code & output contract**: Prints `[PASS] REQ-XX: <title>` for each requirement, `[WORKAROUND arrrrny/<repo>#N]` or `[BLOCKED arrrrny/<repo>#N]` if an issue was filed, and ends with `ALL CHECKS PASSED` (exit 0). Any unexpected assertion failure exits non-zero.
- **Offline determinism strategy**:
  - Local scheduling & delivery use `InMemoryNotificationAdapter` (with deterministic `deliverDue` ticks) and `InMemoryNotificationAdapterV2`.
  - Inbox persistence uses `InMemoryNotificationInboxStore` and `FileNotificationInboxStore` targeting a `Directory.systemTemp.createTempSync(...)` directory cleaned up in teardown.
  - Engagement reporting uses `RecordingEngagementReporter`, `FaultTolerantEngagementReporter`, and `VendureEngagementReporter` pointed at an ephemeral loopback `HttpServer.bind(InternetAddress.loopbackIPv4, 0)` (never a live endpoint).
  - MethodChannel calls on `'zuraffa_notifications'` are intercepted via `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(...)` and a fake `NotificationMessenger` for pure-Dart tests.
  - Permissions are driven by an in-memory `PermissionService` adapter configured for both granted and denied states without OS prompts.

## 4. Exhaustive Requirements Matrix

| ID | Package / Barrel | Feature Area | Public Surface | Core Assertions | Status |
| -- | ---------------- | ------------ | -------------- | --------------- | ------ |
| REQ-01 | `zuraffa_notifications` / `zuraffa_notifications.dart` | Pub.dev placement, path bootstrap & messenger wiring | `installNotificationMessenger`, `defaultNotificationPort` | Example resolves local `path: ../`, installs messenger, returns registered or fallback port | PASS |
| REQ-02 | `zuraffa_notifications_platform_interface` / `zuraffa_notifications_contract.dart` | Shared contract types, tap router & registries | `NotificationAction`, `NotificationImportance`, `PendingNotification`, `NotificationPort`, `NotificationInteraction`, `NotificationChannel`, `NotificationPortV2`, `NotificationTapRouter`, `notificationTapRouters`, `UnregisteredNotificationPort`, `platformNotificationPorts` | Round-trip tap routing, registry reset, `UnregisteredNotificationPort` safe no-op contract | PASS |
| REQ-03 | `zuraffa_notifications_platform_interface` / `zuraffa_notifications_platform_interface.dart` | MethodChannel protocol, wire codec & exceptions | `NotificationImportanceWire`, `ZuraffaNotificationsPlatform`, `DefaultZuraffaNotificationsPlatform`, `NotificationMessenger`, `MissingPluginException`, `PlatformException`, `UnavailableNotificationMessenger`, `MethodChannelZuraffaNotifications`, `MethodChannelNotificationAdapter`, `NotificationWireCodec` | Encode/decode fidelity, `MissingPluginException`/`PlatformException` mapped to `AppFailure` | PASS |
| REQ-04 | `zuraffa_notifications_platform_interface` / `testing.dart` | Platform conformance suite & lifecycle module | `NotificationPlatformConformanceSubject`, `NotificationPlatformLifecycleModule` | Conformance subject passes lifecycle start/stop & closes tap router cleanly | PASS |
| REQ-05 | `zuraffa_notifications_android`, `_ios`, `_macos` | Endorsed OS adapter registration offline | `ZuraffaNotificationsAndroid`, `ZuraffaNotificationsIOS`, `ZuraffaNotificationsMacOS` | Each `registerWith()` installs `MethodChannelZuraffaNotifications` + adapter on fake channel `'zuraffa_notifications'` | PASS |
| REQ-06 | `zuraffa_notifications` / `zuraffa_notifications.dart` | Zorphy v3 domain entities, companions & read-state helper | `InboxNotification`, `InboxNotificationReadState`, `NotificationRequest`, `ScheduledNotification` (+ 18 companions) | Wire round-trip, patch, mock data, lenses/fields, `copyWithReadAt(null)` clears `readAt` | PASS |
| REQ-07 | `zuraffa_notifications` / `zuraffa_notifications.dart` | Notification request repository, query & CRUD use cases | `EntityQuery`, `NotificationRequestRepository`, `CreateNotificationRequestUseCase`, `DeleteNotificationRequestUseCase`, `GetNotificationRequestListUseCase`, `GetNotificationRequestUseCase` | Create → get → list (with `EntityQuery`) → delete returns typed `Result` | WORKAROUND(#598) |
| REQ-08 | `zuraffa_notifications` / `zuraffa_notifications.dart` | In-memory adapters (v1/v2) & permission-gated `NotificationService` | `InMemoryNotificationAdapter`, `InMemoryNotificationAdapterV2`, `NotificationService` | Denied permission returns `Err(PolicyDeniedFailure)`; scheduled only ingests on delivery | PASS |
| REQ-09 | `zuraffa_notifications` / `zuraffa_notifications.dart` | Inbox persistence stores, filter, reconciliation & service | `InboxReconciliation`, `NotificationInboxStore`, `InMemoryNotificationInboxStore`, `FileNotificationInboxStore`, `InboxListFilter`, `NotificationInboxService` | Monotonic read state on `reconcile`, explicit `removedIds` tombstones, atomic JSON persistence | PASS |
| REQ-10 | `zuraffa_notifications` / `zuraffa_notifications.dart` | Engagement reporters & `NotificationsModule` composition | `NotificationEngagementAction`, `NotificationEngagementEvent`, `NotificationEngagementReporter`, `VendureEngagementReporter`, `RecordingEngagementReporter`, `FaultTolerantEngagementReporter`, `vendureEngagementReporter`, `NotificationsModule` | Only `actionId == 'default'` emits `opened`; reporter failure never breaks navigation; module `stop()` releases router | PASS |

### REQ-01: Pub.dev Example Relocation, Local Path Bootstrap & Messenger Wiring

- **Package & Barrel(s)**: `zuraffa_notifications` — `package:zuraffa_notifications/zuraffa_notifications.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications/example/pubspec.yaml`, `packages/zuraffa_notifications/example/README.md`, `packages/zuraffa_notifications/example/lib/main.dart`, `packages/zuraffa_notifications/example/test/example_verification_test.dart`
- **Public Surface Covered**: `installNotificationMessenger`, `defaultNotificationPort`
- **Scenario to Implement**: Create the pub.dev-discoverable example app inside `packages/zuraffa_notifications/example/` with `publish_to: none` and `path: ../` local dependency, call `installNotificationMessenger()` after binding initialization, resolve `defaultNotificationPort()` both before and after registering a custom port in `platformNotificationPorts`, and document why the root `example/` is non-pubdev.
- **Assertions Required**:
  - `packages/zuraffa_notifications/example/pubspec.yaml` declares `publish_to: none` and resolves `zuraffa_notifications` via local `path: ../`.
  - `defaultNotificationPort()` returns an `InMemoryNotificationAdapter` fallback when no platform port is registered, and returns the registered port after `platformNotificationPorts.register(...)`.
  - Calling `installNotificationMessenger()` replaces `UnavailableNotificationMessenger` without throwing in a widget test host.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Pub.dev ignores root `example/` when publishing `packages/zuraffa_notifications` (misplaced-example defect).
  - Root `example/pubspec.yaml` uses hosted `^8.0.0-dev.66` with `pubspec_uses_local_path: false` and hardcodes `ZuraffaPermissionsMacOS.registerWith()` even on Android/iOS.
  - Root `example/lib/main.dart` imports deprecated `package:flutter/material.dart` with `// ignore: deprecated_member_use` instead of `package:material_ui/material_ui.dart`.

### REQ-02: Shared Contract Types, Tap Router & Platform Registries

- **Package & Barrel(s)**: `zuraffa_notifications_platform_interface` — `package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart` (and re-export check from `package:zuraffa_notifications/zuraffa_notifications.dart`)
- **Target Example File(s)**: `packages/zuraffa_notifications_platform_interface/example/bin/zuraffa_notifications_platform_interface_example.dart`
- **Public Surface Covered**: `NotificationAction`, `NotificationImportance`, `PendingNotification`, `NotificationPort`, `NotificationInteraction`, `NotificationChannel`, `NotificationPortV2`, `NotificationTapRouter`, `notificationTapRouters`, `UnregisteredNotificationPort`, `platformNotificationPorts`
- **Scenario to Implement**: Construct `NotificationChannel`, `NotificationAction` (both plain button and `textInput: true` with `placeholder`), `NotificationImportance` values, `PendingNotification`, and `NotificationInteraction`; exercise `NotificationTapRouter` via `notificationTapRouters` (emit, subscribe, close, re-read fresh router); register and reset a `NotificationPort` / `NotificationPortV2` in `platformNotificationPorts`; invoke every method on `UnregisteredNotificationPort`.
- **Assertions Required**:
  - `UnregisteredNotificationPort` returns a typed `Err(AppFailure)` on every operation instead of throwing or returning empty success.
  - `NotificationTapRouter` delivers `actionId`, `deeplink`, and `text` verbatim to listeners; closing via registry reset yields a fresh open router on next lookup.
  - All 11 symbols imported from `zuraffa_notifications_contract.dart` match the identical re-exports from `zuraffa_notifications.dart`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Check whether `NotificationPortV2` carries a versioned name instead of a role-based name (`V2` naming drift).
  - Verify closing `notificationTapRouters`'s controller does not cause `Bad state: Cannot add new events after calling close` on subsequent registrations.

### REQ-03: MethodChannel Protocol, Wire Codec & Error Mapping

- **Package & Barrel(s)**: `zuraffa_notifications_platform_interface` — `package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications_platform_interface/example/bin/zuraffa_notifications_platform_interface_example.dart`
- **Public Surface Covered**: `NotificationImportanceWire`, `ZuraffaNotificationsPlatform`, `DefaultZuraffaNotificationsPlatform`, `NotificationMessenger`, `MissingPluginException`, `PlatformException`, `UnavailableNotificationMessenger`, `MethodChannelZuraffaNotifications`, `MethodChannelNotificationAdapter`, `NotificationWireCodec`
- **Scenario to Implement**: Implement a fake `NotificationMessenger` that records method names/args on channel `'zuraffa_notifications'`, wire it into `MethodChannelZuraffaNotifications` and `MethodChannelNotificationAdapter`, encode/decode every `NotificationImportance` via `NotificationImportanceWire` and payloads via `NotificationWireCodec`, simulate `MissingPluginException` and `PlatformException`, and verify `UnavailableNotificationMessenger` and `DefaultZuraffaNotificationsPlatform` fallbacks.
- **Assertions Required**:
  - Every `NotificationImportance` value round-trips through `NotificationImportanceWire` without loss.
  - `NotificationWireCodec` round-trips actions (including `textInput` + `placeholder`), deeplinks, channels, and pending notifications.
  - `MissingPluginException`, `PlatformException`, and `UnavailableNotificationMessenger` surface typed `Err(AppFailure)` preserving error codes — never raw thrown exceptions.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Unknown importance string on the wire should fall back deterministically or return typed failure rather than crashing.
  - Cold-start `onNotificationTap` event arriving with `text: null` vs missing key must decode cleanly to `NotificationInteraction`.

### REQ-04: Platform Conformance Suite & Lifecycle Module

- **Package & Barrel(s)**: `zuraffa_notifications_platform_interface` — `package:zuraffa_notifications_platform_interface/testing.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications_platform_interface/example/bin/zuraffa_notifications_platform_interface_example.dart`
- **Public Surface Covered**: `NotificationPlatformConformanceSubject`, `NotificationPlatformLifecycleModule`
- **Scenario to Implement**: Instantiate `NotificationPlatformConformanceSubject` against a fake-messenger-backed `MethodChannelZuraffaNotifications` and `DefaultZuraffaNotificationsPlatform`, run its conformance assertions, and start/stop `NotificationPlatformLifecycleModule` twice to verify idempotency and tap-router cleanup.
- **Assertions Required**:
  - `NotificationPlatformConformanceSubject` passes all contract assertions with zero skipped checks.
  - `NotificationPlatformLifecycleModule` cleanly closes the tap router on `stop()` and re-acquires a live router on subsequent `start()`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Double `stop()` or `start()` after `stop()` must remain idempotent and not leak stream subscriptions.
  - Confirm `testing.dart` compiles and runs in pure Dart without importing `package:flutter`.

### REQ-05: Endorsed Android, iOS & macOS Adapters Offline Verification

- **Package & Barrel(s)**: `zuraffa_notifications_android` — `package:zuraffa_notifications_android/zuraffa_notifications_android.dart`; `zuraffa_notifications_ios` — `package:zuraffa_notifications_ios/zuraffa_notifications_ios.dart`; `zuraffa_notifications_macos` — `package:zuraffa_notifications_macos/zuraffa_notifications_macos.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications_android/example/test/example_verification_test.dart`, `packages/zuraffa_notifications_ios/example/test/example_verification_test.dart`, `packages/zuraffa_notifications_macos/example/test/example_verification_test.dart`
- **Public Surface Covered**: `ZuraffaNotificationsAndroid`, `ZuraffaNotificationsIOS`, `ZuraffaNotificationsMacOS`
- **Scenario to Implement**: In each adapter's own `example/` Flutter test, install a mock handler on `MethodChannel('zuraffa_notifications')` via `TestDefaultBinaryMessengerBinding`, invoke `registerWith()`, verify `ZuraffaNotificationsPlatform.instance` and `platformNotificationPorts` point to `MethodChannelZuraffaNotifications` / `MethodChannelNotificationAdapter`, drive `show`, `cancel`, `cancelAll`, `pending`, `delivered`, `setBadgeCount`, and simulate an incoming `onNotificationTap` call back from native. Also test native `PlatformException` error propagation.
- **Assertions Required**:
  - Calling `registerWith()` on each OS class installs both `ZuraffaNotificationsPlatform.instance` and the registered `NotificationPort` in `platformNotificationPorts`.
  - Incoming mock native `onNotificationTap` with `id`, `actionId`, `deeplink`, and `text` emits a matching `NotificationInteraction` on `taps`.
  - Each adapter's `example/pubspec.yaml` declares `publish_to: none` and `path: ../`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `registerWith()` must not throw when called multiple times or when `platformNotificationPorts` was reset between tests.
  - Verify `zuraffa_notifications` declares `default_package` entries matching all three OS packages exactly.

### REQ-06: Zorphy v3 Domain Entities, Companions & Read-State Extension

- **Package & Barrel(s)**: `zuraffa_notifications` — `package:zuraffa_notifications/zuraffa_notifications.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications/example/test/example_verification_test.dart`
- **Public Surface Covered**: `InboxNotification`, `InboxNotificationReadState`, `NotificationRequest`, `ScheduledNotification` (plus 18 Zorphy companion classes rolled up under these 3 parent archetypes)
- **Scenario to Implement**: Build `InboxNotification`, `NotificationRequest`, and `ScheduledNotification` instances using Zorphy factories/constructors; exercise wire round-trip (`toJson`/`fromJson`), `copyWith`, generated `Patch`, `MockData`/fixtures, `Lenses`/`Fields`, value equality, and `InboxNotificationReadState.copyWithReadAt(null)` to clear a previously set `readAt` timestamp.
- **Assertions Required**:
  - Every archetype round-trips through JSON/wire equality identically.
  - Generated `Patch` updates target fields without clobbering unrelated fields.
  - `copyWithReadAt(null)` sets `readAt` to `null` (proving Zorphy's null-skipping `copyWith` is worked around properly).
- **Battle-Test Probes (Likely Real Gaps)**:
  - Nullable field clearing (`readAt`, `deeplink`, `payload`) via `copyWith(readAt: null)` silently keeping the old timestamp if the extension is bypassed.
  - Never hand-edit `*.zorphy.dart` — verify Zorphy companions come directly from generated parts.

### REQ-07: Notification Request Repository, Query & CRUD Use Cases

- **Package & Barrel(s)**: `zuraffa_notifications` — `package:zuraffa_notifications/zuraffa_notifications.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications/example/test/example_verification_test.dart`
- **Public Surface Covered**: `EntityQuery`, `NotificationRequestRepository`, `CreateNotificationRequestUseCase`, `DeleteNotificationRequestUseCase`, `GetNotificationRequestListUseCase`, `GetNotificationRequestUseCase`
- **Scenario to Implement**: Implement a small deterministic in-memory `NotificationRequestRepository` inside the example test and wire all four CRUD use cases (`Create`, `Get`, `GetList` with `EntityQuery`, `Delete`) with a `ZfaContext`. Exercise both happy path and missing-ID lookup/delete error paths.
- **Assertions Required**:
  - Creating a `NotificationRequest` makes it retrievable by `GetNotificationRequestUseCase` and present in `GetNotificationRequestListUseCase(EntityQuery(...))`.
  - Deleting removes it so a subsequent `GetNotificationRequestUseCase` returns a typed `Err` / `null` per contract.
  - Filtering/limiting via `EntityQuery` returns only matching records in deterministic order.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Missing-ID deletion or lookup must not throw an uncaught `StateError`.
  - Check whether `EntityQuery` exported here collides with `zuraffa_permissions`'s `EntityQuery` when both barrels are imported together.

### REQ-08: In-Memory Adapters (v1 & v2) & Permission-Gated `NotificationService`

- **Package & Barrel(s)**: `zuraffa_notifications` — `package:zuraffa_notifications/zuraffa_notifications.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications/example/lib/main.dart`, `packages/zuraffa_notifications/example/test/example_verification_test.dart`
- **Public Surface Covered**: `InMemoryNotificationAdapter`, `InMemoryNotificationAdapterV2`, `NotificationService`
- **Scenario to Implement**: Drive `NotificationService` over both `InMemoryNotificationAdapter` and `InMemoryNotificationAdapterV2` with an in-memory `PermissionService`: (1) denied permission → `ensurePermission`, `showNow`, `showScheduled` return `Err(PolicyDeniedFailure)`; (2) granted permission → `showNow` ingests immediately, `showScheduled` stays pending until `deliverDue(now)` fires, `cancel` and `cancelAll` remove pending entries, and `setBadgeCount` records badge updates.
- **Assertions Required**:
  - Denied permission produces `Err(PolicyDeniedFailure)` — never `Ok(false)` or silent skip.
  - Scheduled notifications do NOT appear in the inbox until `deliverDue` triggers delivery.
  - Both `InMemoryNotificationAdapter` and `InMemoryNotificationAdapterV2` track pending/delivered/badge state consistently.
- **Battle-Test Probes (Likely Real Gaps)**:
  - `InMemoryNotificationAdapterV2` naming contains a version suffix (`V2`) — verify parity with `InMemoryNotificationAdapter` and note any divergence.
  - Port failures injected by a failing test adapter must propagate as `Err(AppFailure)` without being swallowed into empty lists.

### REQ-09: Inbox Persistence Stores, Filter, Reconciliation & `NotificationInboxService`

- **Package & Barrel(s)**: `zuraffa_notifications` — `package:zuraffa_notifications/zuraffa_notifications.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications/example/lib/main.dart`, `packages/zuraffa_notifications/example/test/example_verification_test.dart`
- **Public Surface Covered**: `InboxReconciliation`, `NotificationInboxStore`, `InMemoryNotificationInboxStore`, `FileNotificationInboxStore`, `InboxListFilter`, `NotificationInboxService`
- **Scenario to Implement**: Exercise `NotificationInboxService` against both `InMemoryNotificationInboxStore` and `FileNotificationInboxStore` (backed by a temp directory): ingest entries, list with `InboxListFilter` (all, unread, read), `unreadCount`, `markRead`, `markUnread`, `markAllRead`, `delete`, `deleteAll`, `syncBadge`, and `reconcile` with remote pages + explicit `removedIds` tombstones. Re-open a fresh `FileNotificationInboxStore` on the same path to prove atomic JSON persistence survives restart.
- **Assertions Required**:
  - `reconcile` returns an `InboxReconciliation` summary, keeps read state monotonic (already-read entries stay read even when remote marks them unread), and does NOT delete entries absent from a partial page unless listed in `removedIds`.
  - Reloading `FileNotificationInboxStore` from disk preserves deeplinks, ordering (newest first), and read/unread timestamps.
  - Batch `upsertAll` persists multiple entries in one atomic write without leaving temp files behind.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Corrupt or truncated JSON file on disk should fail cleanly with a typed `AppFailure` rather than crashing startup.
  - `markUnread` after `markRead` must actually clear `readAt` in the persisted JSON file (regression check for null-skipping `copyWith`).

### REQ-10: Engagement Reporters & `NotificationsModule` Lifecycle Composition

- **Package & Barrel(s)**: `zuraffa_notifications` — `package:zuraffa_notifications/zuraffa_notifications.dart`
- **Target Example File(s)**: `packages/zuraffa_notifications/example/lib/main.dart`, `packages/zuraffa_notifications/example/test/example_verification_test.dart`
- **Public Surface Covered**: `NotificationEngagementAction`, `NotificationEngagementEvent`, `NotificationEngagementReporter`, `VendureEngagementReporter`, `RecordingEngagementReporter`, `FaultTolerantEngagementReporter`, `vendureEngagementReporter`, `NotificationsModule`
- **Scenario to Implement**: Start `NotificationsModule` with a constructor-injected `InMemoryNotificationAdapter`, inbox, and permissions module; trigger `handleTap` with `actionId == 'default'`, custom button `'ack'`, and quick-reply `'reply'` with `text`; exercise `RecordingEngagementReporter`, `FaultTolerantEngagementReporter` (wrapping a throwing reporter to confirm failures surface on `engagementFailures` without breaking navigation), and `VendureEngagementReporter` / `vendureEngagementReporter` against a loopback `HttpServer` returning valid GraphQL JSON and HTTP 500. Stop and restart `NotificationsModule`.
- **Assertions Required**:
  - `opened` `NotificationEngagementAction` fires ONLY for `actionId == 'default'`; custom action buttons and quick replies return their deeplink without emitting `opened`.
  - `FaultTolerantEngagementReporter` captures reporter errors without throwing or blocking `handleTap`'s returned deeplink.
  - `VendureEngagementReporter` POSTs valid GraphQL mutation payload (`opened`/`read`/`read_all`) to the loopback server and handles non-2xx responses gracefully.
  - `NotificationsModule.stop()` closes the tap router cleanly and a subsequent `start()` works with a fresh router.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Calling `handleTap` on a deleted/unknown notification ID must still degrade gracefully without throwing.
  - Verify `NotificationsModule.dependsOn` contains `'zuraffa_permissions'` and has zero hidden service-locator lookups.

## 5. Public API Coverage Accounting

| Package | Barrel | Total Symbols | Primary Symbols | Zorphy Companions (Parents) | Covered by REQs | Unaccounted |
| ------- | ------ | ------------- | --------------- | --------------------------- | --------------- | ----------- |
| `zuraffa_notifications` | `zuraffa_notifications.dart` | `47` | `29` | `18` (`3`: `InboxNotification`, `NotificationRequest`, `ScheduledNotification`) | `REQ-01`, `REQ-06..REQ-10` | `0` |
| `zuraffa_notifications_platform_interface` | `zuraffa_notifications_contract.dart` | `11` | `11` | `0` (`0`) | `REQ-02` | `0` |
| `zuraffa_notifications_platform_interface` | `zuraffa_notifications_platform_interface.dart` | `21` | `21` | `0` (`0`) | `REQ-02`, `REQ-03` | `0` |
| `zuraffa_notifications_platform_interface` | `testing.dart` | `2` | `2` | `0` (`0`) | `REQ-04` | `0` |
| `zuraffa_notifications_android` | `zuraffa_notifications_android.dart` | `1` | `1` | `0` (`0`) | `REQ-05` | `0` |
| `zuraffa_notifications_ios` | `zuraffa_notifications_ios.dart` | `1` | `1` | `0` (`0`) | `REQ-05` | `0` |
| `zuraffa_notifications_macos` | `zuraffa_notifications_macos.dart` | `1` | `1` | `0` (`0`) | `REQ-05` | `0` |

## 6. Gap & Workaround Log

Appended in real time by `package-example-build` whenever a real package or ecosystem misfire is discovered and filed via `/oracle-create-issue`.

| Req ID | Owning Repo | Misfire Summary | Issue (`/oracle-create-issue`) | Workaround / Status |
| ------ | ----------- | --------------- | ------------------------------ | ------------------- |
| REQ-07 | `arrrrny/zuraffa_core` | Both `zuraffa_notifications` and `zuraffa_permissions` export identical duplicate `EntityQuery` classes, causing `ambiguous_import` when both barrels are imported together | https://github.com/arrrrny/zuraffa_core/issues/598 | `WORKAROUND(entity-query-barrel-collision)` — `hide EntityQuery` on `zuraffa_permissions` import in `packages/zuraffa_notifications/example/test/example_verification_test.dart`; tracked in `.workarounds/entity-query-barrel-collision/workaround.md` |
