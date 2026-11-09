import 'package:zuraffa_notifications/zuraffa_notifications.dart';

import 'notification_platform_interface.dart';
import 'notification_wire_codec.dart';

/// Bridges the [ZuraffaNotificationsPlatform] native implementation onto
/// the package's [NotificationPort] — apps register the real stack
/// through the same DI seam:
///
/// ```dart
/// registerNotificationDependencies(
///   getIt,
///   port: MethodChannelNotificationAdapter(),
/// );
/// ```
class MethodChannelNotificationAdapter implements NotificationPort {
  /// The native platform instance.
  final ZuraffaNotificationsPlatform platform;

  MethodChannelNotificationAdapter({ZuraffaNotificationsPlatform? platform})
    : platform = platform ?? ZuraffaNotificationsPlatform.instance;

  @override
  Future<void> show(PendingNotification notification) async {
    await platform.showNotification(
      NotificationWireCodec.toWireMap(notification),
    );
  }

  @override
  Future<bool> cancel(String id) => platform.cancelNotification(id);

  @override
  Future<void> cancelAll() => platform.cancelAllNotifications();

  @override
  Future<List<PendingNotification>> pending() async {
    final raw = await platform.getPendingNotifications();
    return [for (final entry in raw) _fromMap(entry)];
  }

  @override
  Future<List<PendingNotification>> delivered() async {
    final raw = await platform.getDeliveredNotifications();
    return [for (final entry in raw) _fromMap(entry)];
  }

  @override
  Future<void> setBadgeCount(int count) => platform.setBadgeCount(count);

  static PendingNotification _fromMap(Map<String, Object?> map) {
    return NotificationWireCodec.fromWireMap(map);
  }
}
