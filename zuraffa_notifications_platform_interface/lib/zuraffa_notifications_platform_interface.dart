/// The platform interface for zuraffa_notifications: the
/// MethodChannel protocol every native implementation speaks, plus the
/// [MethodChannelNotificationAdapter] bridging onto NotificationPort.
library;

export 'src/notification_platform_interface.dart';
export 'src/method_channel_zuraffa_notifications.dart';
export 'src/method_channel_notification_adapter.dart';
export 'src/notification_wire_codec.dart';
