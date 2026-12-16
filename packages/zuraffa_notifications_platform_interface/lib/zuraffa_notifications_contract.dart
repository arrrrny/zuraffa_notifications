/// The shared notification contract, framework-free: the port family and
/// its value types, the tap router and the platform port registry.
///
/// This is the library the app-facing package re-exports, so it must stay
/// importable from plain Dart (`dart test`) — no Flutter imports here. The
/// Flutter-facing MethodChannel bridge lives in
/// `zuraffa_notifications_platform_interface.dart`.
library;

export 'src/notification_action.dart';
export 'src/notification_importance.dart';
export 'src/notification_port.dart';
export 'src/notification_port_v2.dart';
export 'src/notification_tap_router.dart';
export 'src/platform_notification_ports.dart';
