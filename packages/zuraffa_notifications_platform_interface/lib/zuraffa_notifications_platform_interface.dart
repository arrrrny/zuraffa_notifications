/// The platform interface for zuraffa_notifications: the shared
/// notification contract (the port family, delivery types, tap router and
/// platform port registry), the MethodChannel protocol every native
/// implementation speaks, and the [MethodChannelNotificationAdapter]
/// bridging onto NotificationPort.
library;

export 'src/notification_action.dart';
export 'src/notification_importance.dart';
export 'src/notification_port.dart';
export 'src/notification_port_v2.dart';
export 'src/notification_tap_router.dart';
export 'src/platform_notification_ports.dart';
export 'src/notification_platform_interface.dart';
export 'src/notification_messenger.dart';
export 'src/method_channel_zuraffa_notifications.dart';
export 'src/method_channel_notification_adapter.dart';
export 'src/notification_wire_codec.dart';

// The framework-free contract (port family, value types, tap router,
// platform port registry) lives in zuraffa_notifications_contract.dart and
// is re-exported here so an OS package needs one import.
export 'zuraffa_notifications_contract.dart';
