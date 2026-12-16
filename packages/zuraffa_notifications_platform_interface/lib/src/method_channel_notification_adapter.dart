import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';

import 'notification_platform_interface.dart';
import 'notification_wire_codec.dart';

/// Bridges the [ZuraffaNotificationsPlatform] native implementation onto
/// the package's [NotificationPort] — apps register the real stack
/// through the module or a constructor-injected port:
///
/// ```dart
/// final module = NotificationsModule(port: MethodChannelNotificationAdapter());
/// ```
///
/// Every call runs under the context's [ZfaPlatformCallGuard]: a cancelled
/// context answers a typed [CancelledFailure] instead of throwing, and a
/// channel failure is mapped into the canonical [AppFailure] taxonomy at
/// this boundary. [dispose] releases the platform (including its tap
/// stream).
class MethodChannelNotificationAdapter implements NotificationPort {
  /// The native platform instance.
  final ZuraffaNotificationsPlatform platform;

  MethodChannelNotificationAdapter({ZuraffaNotificationsPlatform? platform})
    : platform = platform ?? ZuraffaNotificationsPlatform.instance;

  static const ZfaPlatformCallGuard _guard = ZfaPlatformCallGuard();

  @override
  Future<void> dispose() => platform.dispose();

  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) {
    return _guard.run(
      () => platform.showNotification(
        NotificationWireCodec.toWireMap(notification),
      ),
      context: context,
    );
  }

  @override
  Future<Result<bool, AppFailure>> cancel(String id, ZfaContext context) {
    return _guard.run(() => platform.cancelNotification(id), context: context);
  }

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) {
    return _guard.run(platform.cancelAllNotifications, context: context);
  }

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) {
    return _guard.run(() async {
      final raw = await platform.getPendingNotifications();
      return [for (final entry in raw) _fromMap(entry)];
    }, context: context);
  }

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) {
    return _guard.run(() async {
      final raw = await platform.getDeliveredNotifications();
      return [for (final entry in raw) _fromMap(entry)];
    }, context: context);
  }

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) {
    return _guard.run(() => platform.setBadgeCount(count), context: context);
  }

  static PendingNotification _fromMap(Map<String, Object?> map) {
    return NotificationWireCodec.fromWireMap(map);
  }
}
