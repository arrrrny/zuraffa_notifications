import 'package:zuraffa_notifications/zuraffa_notifications.dart';

import 'method_channel_zuraffa_notifications.dart';
import 'notification_platform_interface.dart';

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
    await platform.showNotification({
      'id': notification.id,
      'title': notification.title,
      'body': notification.body,
      if (notification.subtitle != null) 'subtitle': notification.subtitle,
      if (notification.category != null) 'category': notification.category,
      if (notification.deeplink != null) 'deeplink': notification.deeplink,
      if (notification.payload.isNotEmpty) 'payload': notification.payload,
      'importance': NotificationImportanceWire.fromIndex(
        notification.importance.index,
      ),
      if (notification.scheduledAt != null)
        'scheduledAt': notification.scheduledAt,
    });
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
    return PendingNotification(
      id: '${map['id'] ?? ''}',
      title: '${map['title'] ?? ''}',
      body: '${map['body'] ?? ''}',
      subtitle: map['subtitle'] == null ? null : '${map['subtitle']}',
      category: map['category'] == null ? null : '${map['category']}',
      deeplink: map['deeplink'] == null ? null : '${map['deeplink']}',
      payload: map['payload'] is Map
          ? Map<String, Object?>.from(map['payload'] as Map)
          : const {},
      importance:
          NotificationImportance.values[NotificationImportanceWire.toIndex(
            '${map['importance'] ?? 'default'}',
          )],
      scheduledAt: map['scheduledAt'] is int ? map['scheduledAt'] as int : null,
    );
  }
}
