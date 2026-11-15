# Changelog

## 7.4.3 - 2026-11-15

- Fixed: identity fields are cast out of the method-channel map, never string-interpolated — action buttons and text-input now render on notifications (interpolation had rendered `Optional(<id>)` into the action category identifier so UNUserNotificationCenter matched nothing). [#26]
- Mono-version fleet alignment to 7.4.3.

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
