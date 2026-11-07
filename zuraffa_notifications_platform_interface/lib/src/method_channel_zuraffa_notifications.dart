import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;

import 'notification_platform_interface.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';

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
    final removed = await channel.invokeMethod<bool>('cancelNotification', id);
    return removed ?? false;
  }

  @override
  Future<void> cancelAllNotifications() async {
    await channel.invokeMethod<void>('cancelAllNotifications');
  }

  @override
  Future<List<Map<String, Object?>>> getPendingNotifications() async {
    final raw = await channel.invokeMethod<List<Object?>>(
      'getPendingNotifications',
    );
    return _normalizeList(raw);
  }

  @override
  Future<List<Map<String, Object?>>> getDeliveredNotifications() async {
    final raw = await channel.invokeMethod<List<Object?>>(
      'getDeliveredNotifications',
    );
    return _normalizeList(raw);
  }

  @override
  Future<bool> openNotificationSettings() async {
    final launched = await channel.invokeMethod<bool>(
      'openNotificationSettings',
    );
    return launched ?? false;
  }

  @override
  Future<void> registerChannel(Map<String, Object?> channel) async {
    await MethodChannelZuraffaNotifications.channel.invokeMethod<void>(
      'registerChannel',
      channel,
    );
  }

  @override
  Future<void> setBadgeCount(int count) async {
    await channel.invokeMethod<void>('setBadgeCount', count);
  }

  /// The stream of notification taps the native plugins forward as
  /// `onNotificationTap` invocations. Subscribe and route each
  /// interaction into [NotificationInboxService.handleTap] (or your
  /// own router).
  static final StreamController<NotificationInteraction> _taps =
      StreamController.broadcast();

  static Stream<NotificationInteraction> get taps => _taps.stream;

  /// Wires the channel's native→Dart tap events onto the [taps]
  /// stream. Must be called AFTER the Flutter binding is initialized
  /// (i.e. from main() after WidgetsFlutterBinding.ensureInitialized(),
  /// or from a post-frame callback). Calling this during plugin
  /// registration will throw because the binary messenger is not yet
  /// available.
  static void listenForTaps() {
    channel.setMethodCallHandler((call) async {
      if (call.method != 'onNotificationTap') return null;
      final args = call.arguments;
      if (args is Map) {
        final map = <String, Object?>{
          for (final e in args.entries) '${e.key}': e.value,
        };
        _taps.add(
          NotificationInteraction(
            notificationId: '${map['id'] ?? ''}',
            actionId: '${map['actionId'] ?? 'default'}',
            deeplink: map['deeplink'] == null ? null : '${map['deeplink']}',
            timestamp: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }
      return null;
    });
    // Tell native the Dart handler is live so a buffered cold-start
    // tap (Android holds the launcher intent until now) is flushed.
    // Implementations without buffering just ignore the call.
    channel.invokeMethod<void>('tapsReady').catchError((Object _) {});
  }

  static List<Map<String, Object?>> _normalizeList(List<Object?>? raw) {
    if (raw == null) return const [];
    return [
      for (final entry in raw)
        if (entry is Map<Object?, Object?>)
          {for (final e in entry.entries) '${e.key}': e.value},
    ];
  }
}
