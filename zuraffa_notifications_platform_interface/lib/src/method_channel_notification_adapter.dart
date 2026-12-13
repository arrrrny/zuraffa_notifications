import 'package:flutter/services.dart';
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
/// A channel failure is mapped at this boundary into a typed [AppFailure] —
/// a `PlatformException`, a `MissingPluginException` (no native handler
/// registered) or any other thrown `Exception` never escapes as a raw
/// exception.
class MethodChannelNotificationAdapter implements NotificationPort {
  /// The native platform instance.
  final ZuraffaNotificationsPlatform platform;

  MethodChannelNotificationAdapter({ZuraffaNotificationsPlatform? platform})
    : platform = platform ?? ZuraffaNotificationsPlatform.instance;

  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) {
    context.throwIfCancelled();
    return _guard(
      () => platform.showNotification(
        NotificationWireCodec.toWireMap(notification),
      ),
    );
  }

  @override
  Future<Result<bool, AppFailure>> cancel(String id, ZfaContext context) {
    context.throwIfCancelled();
    return _guard(() => platform.cancelNotification(id));
  }

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) {
    context.throwIfCancelled();
    return _guard(platform.cancelAllNotifications);
  }

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) {
    context.throwIfCancelled();
    return _guard(() async {
      final raw = await platform.getPendingNotifications();
      return [for (final entry in raw) _fromMap(entry)];
    });
  }

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) {
    context.throwIfCancelled();
    return _guard(() async {
      final raw = await platform.getDeliveredNotifications();
      return [for (final entry in raw) _fromMap(entry)];
    });
  }

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) {
    context.throwIfCancelled();
    return _guard(() => platform.setBadgeCount(count));
  }

  /// Runs [body] and converts every channel failure into a typed [Err] so
  /// the [NotificationPort] contract ("a platform failure is an
  /// `Err(AppFailure)`, never a thrown raw exception") holds at this
  /// boundary.
  static Future<Result<T, AppFailure>> _guard<T>(
    Future<T> Function() body,
  ) async {
    try {
      return Ok(await body());
    } on PlatformException catch (error) {
      return Err(mapPlatformException(error));
    } on MissingPluginException catch (error) {
      return Err(mapMissingPluginException(error));
    } on Exception catch (error) {
      return Err(
        AppFailure.unexpected(
          message: 'Notification channel failed: $error',
          code: 'channel_error',
        ),
      );
    }
  }

  /// Maps a native channel error onto the v8 failure vocabulary.
  ///
  /// `zuraffa_core` has no dedicated `PermissionDeniedFailure` /
  /// `UnavailableFailure` variants, so a refusal becomes
  /// [AppFailure.policyDenied], an unresponsive platform becomes
  /// [AppFailure.timeout], a transport-ish code becomes
  /// [AppFailure.network] carrying the native code as `vendorCode`, and
  /// anything else is surfaced as [AppFailure.unexpected].
  static AppFailure mapPlatformException(PlatformException error) {
    final message = error.message ?? 'Native notification channel failed.';
    final code = error.code;
    if (code.contains('permission') || code.contains('denied')) {
      return AppFailure.policyDenied(message: message, code: code);
    }
    if (code.contains('timeout')) {
      return AppFailure.timeout(message: message, code: code);
    }
    if (code.contains('network') || code.contains('unavailable')) {
      return AppFailure.network(message: message, code: code, vendorCode: code);
    }
    return AppFailure.unexpected(message: message, code: code);
  }

  /// Maps a missing native registration onto the v8 failure vocabulary.
  ///
  /// `MethodChannel.invokeMethod` throws [MissingPluginException] when no
  /// handler is registered (desktop/web, or a federated package that never
  /// registered), which is a platform failure like any other.
  static AppFailure mapMissingPluginException(MissingPluginException error) {
    return AppFailure.unexpected(
      message:
          error.message ??
          'No notification platform implementation is registered.',
      code: 'missing_plugin',
    );
  }

  static PendingNotification _fromMap(Map<String, Object?> map) {
    return NotificationWireCodec.fromWireMap(map);
  }
}
