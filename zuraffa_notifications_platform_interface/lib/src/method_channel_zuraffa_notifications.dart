import 'package:flutter/services.dart';

import 'notification_platform_interface.dart';

/// The MethodChannel client half for notifications — the native
/// Kotlin/Swift plugins implement the same channel name and protocol.
class MethodChannelZuraffaNotifications extends ZuraffaNotificationsPlatform {
  /// The shared channel every platform package registers.
  static const MethodChannel channel = MethodChannel('zuraffa_notifications');

  @override
  Future<void> showNotification(Map<String, Object?> notification) async {
    await channel.invokeMethod<void>('showNotification', notification);
  }

  @override
  Future<bool> cancelNotification(String id) async {
    final removed = await channel.invokeMethod<bool>(
      'cancelNotification',
      id,
    );
    return removed ?? false;
  }

  @override
  Future<void> cancelAllNotifications() async {
    await channel.invokeMethod<void>('cancelAllNotifications');
  }

  @override
  Future<List<Map<String, Object?>>> getPendingNotifications() async {
    final raw = await channel
        .invokeMethod<List<Object?>>('getPendingNotifications');
    return _normalizeList(raw);
  }

  @override
  Future<List<Map<String, Object?>>> getDeliveredNotifications() async {
    final raw = await channel
        .invokeMethod<List<Object?>>('getDeliveredNotifications');
    return _normalizeList(raw);
  }

  @override
  Future<bool> openNotificationSettings() async {
    final launched =
        await channel.invokeMethod<bool>('openNotificationSettings');
    return launched ?? false;
  }

  @override
  Future<void> registerChannel(Map<String, Object?> channel) async {
    await this.channel.invokeMethod<void>('registerChannel', channel);
  }

  static List<Map<String, Object?>> _normalizeList(List<Object?>? raw) {
    if (raw == null) return const [];
    return [
      for (final entry in raw)
        if (entry is Map<Object?, Object?>)
          {
            for (final e in entry.entries) '${e.key}': e.value,
          },
    ];
  }
}
