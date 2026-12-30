## 8.0.0-dev.72 - 2026-12-30

Release 8.0.0-dev.72: core/codegen 8.0.0-dev.72, zorphy 3.11.8, zuraffa_ci 1.5.13, mutation_test 2.0.11, mutation_gate 0.20.2

## 8.0.0-dev.70 - 2026-12-28

Mono-version alignment to 8.0.0-dev.70 (zuraffa_core ^8.0.0-dev.70, zorphy 3.11.7, zuraffa_ci 1.5.12, mutation_gate 0.20.1, mutation_test 2.0.9).

## 8.0.0-dev.66 - 2026-12-25

8.0.0-dev.66 train line (core/codegen/zuraffa/flutter dev.66), zorphy 3.11.4, mutation_gate 0.19.0, mutation_test 2.0.7, zuraffa_ci 1.5.8.

## 8.0.0-dev.63 - 2026-12-23

dev.63 release: zorphy 3.11.2, zuraffa_ci 1.5.7, mutation_test 2.0.5, mutation_gate 0.18.7

## 8.0.0-dev.61 - 2026-12-23

dev.61 release: zorphy 3.11.1, zuraffa_ci 1.5.5, mutation_test 2.0.4, mutation_gate 0.18.6

## 8.0.0-dev.60 - 2026-12-22

dev.60 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.58 - 2026-12-21

### Changed
- Mono-version alignment to 8.0.0-dev.58: fleet deps and the mutation toolchain floors move together.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.45 - 2026-12-17

Zuraffa 8.0.0-dev.45: zorphy ^3.9.5, zuraffa_core ^8.0.0-dev.45

## 8.0.0-dev.37 - 2026-12-13

- Migrated the federated family onto the Zuraffa v8 kernel (`zuraffa_core ^8.0.0-dev.37`) and Zorphy 3.8.2.
- `get_it`, `package:zuraffa` and the generated `lib/src/di/` tree are gone; `NotificationsModule implements ZfaModule` (`dependsOn: {'zuraffa_permissions'}`) exposes the port, permission service, inbox and service as constructor-injected getters.
- `NotificationPort` (and its v2 extension) methods take a trailing `ZfaContext` and return `Result<T, AppFailure>`; platform adapters map native errors to typed failures at the boundary.
- Entities use Zorphy v3 archetypes with `.zorphy.dart` parts only; every `.g.dart` part/file and json_serializable are removed.

## 7.6.1 - 2026-11-20

- Fleet alignment to 7.6.1 and pub.dev 160/160 pana compliance.

# Changelog

## 7.3.8 - 2026-11-07

- `registerWith()` now wires the real `NotificationPort` via `setPlatformNotificationPortFactory`, so any app depending on this package gets OS notifications by default instead of the in-memory no-op.
- Ship `content.sound = .default` on macOS notification content — without a sound macOS never registered the app for banners and silently swallowed every notification.
- Depend on `zuraffa_notifications` ^7.3.8 (the factory API) and bump the platform interface to ^7.3.8.

## 7.3.7 - 2026-11-07

Ship a Swift Package manifest so the macOS plugin builds under Swift Package Manager (issue #6). The package had only a CocoaPods podspec, so a host app with `swift_package_manager_enabled: {macos: true}` generated a `FlutterGeneratedPluginSwiftPackage` that omitted this plugin and failed to compile with `unable to resolve module dependency`.

- Add `macos/zuraffa_notifications_macos/Package.swift` and move the source to `Sources/zuraffa_notifications_macos/`, matching the layout `zuraffa_permissions_macos` already uses.
- Retarget the podspec to `FlutterMacOS` and the new source path so CocoaPods hosts keep working.
- Fix the macOS source: `import FlutterMacOS` (was `import Flutter`), `registrar.messenger` as a property (was a call), `import UIKit` guarded by `#if canImport(UIKit)`, the static channel made `fileprivate` so the tap delegate can read it, and the `@objc optional` delegate calls optional-chained.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: the whole zuraffa family ships at one version; the outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService).

## 7.3.0 - 2026-10-30

- Notification inbox revamp: typed local notifications with a profile-tab inbox (accumulate + deeplinks, read/unread, delete/delete-all, badge counts, Vendure engagement reporting), the platform interface + federated adapters, and the DI composition root — published as the first member release of this package.
