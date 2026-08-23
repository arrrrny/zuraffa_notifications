# zuraffa_notifications

Typed local notifications for the Zuraffa ecosystem.

## Usage

```dart
final notifications = NotificationService(
  permissions: PermissionService(), // from zuraffa_permissions
);

if (await notifications.ensurePermission()) {
  await notifications.showNow(id: welcome, title: Hi, body: You in?);
  await notifications.showScheduled(
    id: remind, title: Reminder, body: Stand up, scheduledAt: later,
  );
}
```

## Design

- **NotificationPort** — show/cancel/cancelAll/pending/delivered; platform adapters (zuraffa_notifications_android/ios/…) implement it as federated siblings.
- **NotificationService** — gates delivery behind the notifications permission (via zuraffa_permissions); permanently-denied returns false so the caller routes to settings.
- **InMemoryNotificationAdapter** — pure-Dart scheduler + delivery log (deliverDue tick) so notification logic tests without a platform.
- Entities generated via the zfa CLI (Zorphy); `registerNotificationDependencies` wires the stack onto GetIt.

## Federated platform packages

Real native implementations as federated sub-packages:

```text
zuraffa_notifications/
├── zuraffa_notifications_platform_interface/   # MethodChannel protocol + NotificationPort bridge
├── zuraffa_notifications_android/              # Kotlin — NotificationCompat, channels, active-notification introspection
├── zuraffa_notifications_ios/                 # Swift — UNUserNotificationCenter (scheduling, categories, delivered)
└── zuraffa_notifications_macos/               # Swift — same UNUserNotificationCenter via AppKit settings
```

Wire the native stack:
```dart
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

registerNotificationDependencies(
  getIt,
  port: MethodChannelNotificationAdapter(),  // routes to the native plugin
);
```
