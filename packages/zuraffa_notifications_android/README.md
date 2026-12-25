# zuraffa_notifications_android

The Android implementation of zuraffa_notifications (NotificationCompat).

The Android adapter for zuraffa_notifications — NotificationCompat channels, tap-intent routing, and badge counts over the platform interface's MethodChannel protocol. Register it in a Flutter app through the federated plugin mechanism; the app-facing package resolves the adapter automatically.

## Install

```yaml
dependencies:
  zuraffa_notifications_android: ^8.0.0-dev.66
```

The app-facing `zuraffa_notifications` package pulls the right platform
adapter in automatically; declare this member explicitly only when you
register the federated stack by hand.

Part of the [zuraffa](https://zuraffa.com) ecosystem — mono-versioned with
the fleet (7.3.2).
