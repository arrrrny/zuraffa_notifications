# zuraffa_notifications_macos

The macOS implementation of zuraffa_notifications (UNUserNotificationCenter).

The macOS adapter for zuraffa_notifications — the same UNUserNotificationCenter contract as iOS over the platform interface's MethodChannel protocol, for desktop apps shipping notifications.

## Install

```yaml
dependencies:
  zuraffa_notifications_macos: ^8.0.0-dev.66
```

The app-facing `zuraffa_notifications` package pulls the right platform
adapter in automatically; declare this member explicitly only when you
register the federated stack by hand.

Part of the [zuraffa](https://zuraffa.com) ecosystem — mono-versioned with
the fleet (7.3.2).
