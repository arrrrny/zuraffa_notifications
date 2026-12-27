# zuraffa_notifications_platform_interface Example

Pure-Dart self-verifying example covering the shared notification contract,
MethodChannel wire codec, error mapping, conformance subject, and lifecycle
module without importing Flutter.

## Setup & Run

```bash
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_notifications_platform_interface_example.dart
```

## Feature × Public Surface × Assertion Matrix

| Req | Feature Area | Public Surface | Core Assertions | Status |
| --- | ------------ | -------------- | --------------- | ------ |
| REQ-02 | Shared contract types, tap router & registries | `NotificationAction`, `NotificationImportance`, `PendingNotification`, `NotificationPort`, `NotificationInteraction`, `NotificationChannel`, `NotificationPortV2`, `NotificationTapRouter`, `notificationTapRouters`, `UnregisteredNotificationPort`, `platformNotificationPorts` | Round-trip tap routing, safe reset/close, `UnregisteredNotificationPort` safe no-op contract | PASS |
| REQ-03 | MethodChannel protocol, wire codec & error mapping | `NotificationImportanceWire`, `ZuraffaNotificationsPlatform`, `DefaultZuraffaNotificationsPlatform`, `NotificationMessenger`, `MissingPluginException`, `PlatformException`, `UnavailableNotificationMessenger`, `MethodChannelZuraffaNotifications`, `MethodChannelNotificationAdapter`, `NotificationWireCodec` | Wire round-trip, unknown importance fallback, missing/null tap `text`, typed `Err(AppFailure)` codes | PASS |
| REQ-04 | Platform conformance suite & lifecycle module | `NotificationPlatformConformanceSubject`, `NotificationPlatformLifecycleModule` | Conformance subject register/invoke/cancelledContext; idempotent start/stop/restart | PASS |

## Known Gaps & Workarounds

- None. Note: `UnregisteredNotificationPort` intentionally returns safe no-op
  `Ok` results per `lib/src/platform_notification_ports.dart`.
