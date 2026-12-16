import 'dart:async';

import 'package:flutter/services.dart';

import 'notification_platform_interface.dart';
import 'notification_wire_codec.dart';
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

  bool _tapsWired = false;

  /// How many live instances have the shared channel's tap handler wired.
  /// The channel and its handler are static, so the handler is uninstalled
  /// only when the last owner releases it.
  static int _tapWiringOwners = 0;

  /// Wires the channel's native→Dart tap events onto [taps] and tells
  /// native the Dart handler is live so a buffered cold-start tap
  /// (Android holds the launcher intent until now) is flushed.
  ///
  /// Must be called AFTER the Flutter binding is initialized (from
  /// `main()` after `WidgetsFlutterBinding.ensureInitialized()`, or a
  /// post-frame callback). Implementations without buffering just ignore
  /// the `tapsReady` call. Idempotent.
  @override
  Future<void> listenForTaps() async {
    channel.setMethodCallHandler(_handleMethodCall);
    if (!_tapsWired) {
      _tapsWired = true;
      _tapWiringOwners++;
    }
    try {
      await channel.invokeMethod<void>('tapsReady');
    } on MissingPluginException {
      // No native handler is registered (desktop/web/tests): the
      // `tapsReady` hint is best-effort and the Dart side is still wired.
    }
  }

  static Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onNotificationTap') return null;
    final args = call.arguments;
    if (args is Map) {
      notificationTapRouter.add(
        NotificationWireCodec.tapFromMap(
          args,
          timestampMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
    return null;
  }

  /// Releases this instance's share of the tap wiring and the platform
  /// resources. The shared handler is uninstalled only when the last
  /// instance that wired it disposes.
  @override
  Future<void> dispose() async {
    if (_tapsWired) {
      _tapsWired = false;
      _tapWiringOwners--;
      if (_tapWiringOwners == 0) {
        channel.setMethodCallHandler(null);
      }
    }
    await super.dispose();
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
