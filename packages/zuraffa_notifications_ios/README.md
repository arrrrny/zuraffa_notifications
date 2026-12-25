# zuraffa_notifications_ios

The iOS implementation of zuraffa_notifications (UNUserNotificationCenter).

The iOS adapter for zuraffa_notifications — UNUserNotificationCenter delegation (with coexisting-delegate forwarding for firebase_messaging / flutter_local_notifications), tap routing, and badge counts over the platform interface's MethodChannel protocol.

## Install

```yaml
dependencies:
  zuraffa_notifications_ios: ^8.0.0-dev.66
```

The app-facing `zuraffa_notifications` package pulls the right platform
adapter in automatically; declare this member explicitly only when you
register the federated stack by hand.

Part of the [zuraffa](https://zuraffa.com) ecosystem — mono-versioned with
the fleet (7.3.2).
