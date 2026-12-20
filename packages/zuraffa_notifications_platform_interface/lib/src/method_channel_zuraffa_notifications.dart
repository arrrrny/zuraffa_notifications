import 'dart:async';

import 'notification_messenger.dart';
import 'notification_platform_interface.dart';
import 'notification_tap_router.dart';
import 'notification_wire_codec.dart';

/// The channel client half for notifications — the native Kotlin/Swift
/// plugins implement the same channel name and protocol.
///
/// The channel itself is not owned here: [notificationMessenger] is the
/// installed messenger (a Flutter `MethodChannel` in an app, a fake in a
/// test), so this package stays kernel-only.
final class MethodChannelZuraffaNotifications
    extends ZuraffaNotificationsPlatform {
  /// The channel name every platform package registers on.
  static const String channelName = 'zuraffa_notifications';

  NotificationMessenger get _channel => notificationMessenger;

  @override
  Future<void> showNotification(Map<String, Object?> notification) async {
    await _channel.invokeMethod<void>('showNotification', notification);
  }

  @override
  Future<bool> cancelNotification(String id) async {
    final removed = await _channel.invokeMethod<bool>('cancelNotification', id);
    return removed ?? false;
  }

  @override
  Future<void> cancelAllNotifications() async {
    await _channel.invokeMethod<void>('cancelAllNotifications');
  }

  @override
  Future<List<Map<String, Object?>>> getPendingNotifications() async {
    final raw = await _channel.invokeMethod<List<Object?>>(
      'getPendingNotifications',
    );
    return _normalizeList(raw);
  }

  @override
  Future<List<Map<String, Object?>>> getDeliveredNotifications() async {
    final raw = await _channel.invokeMethod<List<Object?>>(
      'getDeliveredNotifications',
    );
    return _normalizeList(raw);
  }

  @override
  Future<bool> openNotificationSettings() async {
    final launched = await _channel.invokeMethod<bool>(
      'openNotificationSettings',
    );
    return launched ?? false;
  }

  @override
  Future<void> registerChannel(Map<String, Object?> channel) async {
    await _channel.invokeMethod<void>('registerChannel', channel);
  }

  @override
  Future<void> setBadgeCount(int count) async {
    await _channel.invokeMethod<void>('setBadgeCount', count);
  }

  bool _tapsWired = false;

  /// How many live instances have the shared channel's tap handler wired.
  /// The channel and its handler are shared, so the handler is uninstalled
  /// only when the last owner releases it.
  static int _tapWiringOwners = 0;

  /// Wires the channel's native→Dart tap events onto [taps] and tells
  /// native the Dart handler is live so a buffered cold-start tap
  /// (Android holds the launcher intent until now) is flushed.
  ///
  /// Must be called AFTER the host's messenger is installed (a Flutter app
  /// calls it after `WidgetsFlutterBinding.ensureInitialized()`).
  /// Implementations without buffering just ignore the `tapsReady` call.
  /// Idempotent.
  @override
  Future<void> listenForTaps() async {
    _channel.setMethodCallHandler(_handleMethodCall);
    if (!_tapsWired) {
      _tapsWired = true;
      _tapWiringOwners++;
    }
    try {
      await _channel.invokeMethod<void>('tapsReady');
    } on MissingPluginException {
      // No native handler is registered (desktop/web/tests): the
      // `tapsReady` hint is best-effort and the Dart side is still wired.
    }
  }

  static Future<Object?> _handleMethodCall(
    String method,
    Object? arguments,
  ) async {
    if (method != 'onNotificationTap') return null;
    if (arguments is Map) {
      notificationTapRouter.add(
        NotificationWireCodec.tapFromMap(
          arguments,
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
        _channel.setMethodCallHandler(null);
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
