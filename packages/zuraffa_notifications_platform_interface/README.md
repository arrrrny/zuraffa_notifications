# zuraffa_notifications_platform_interface

The platform interface for zuraffa_notifications — MethodChannel protocol + NotificationPort bridge.

The MethodChannel protocol every zuraffa_notifications platform adapter implements, plus the `NotificationPort` bridge onto the package's DI seam. Federated members (`zuraffa_notifications_android` / `_ios` / `_macos`) depend on this contract; the app-facing `zuraffa_notifications` package re-exports the port.

## Install

```yaml
dependencies:
  zuraffa_notifications_platform_interface: ^8.0.0-dev.66
```

The app-facing `zuraffa_notifications` package pulls the right platform
adapter in automatically; declare this member explicitly only when you
register the federated stack by hand.

Part of the [zuraffa](https://zuraffa.com) ecosystem — mono-versioned with
the fleet (7.3.2).
