import 'package:zuraffa_permissions/zuraffa_permissions.dart';
import 'package:zuraffa/zuraffa.dart';

import 'data/permission/in_memory_notification_adapter.dart';
import 'domain/entities/enums/notification_importance.dart';
import 'domain/permission/notification_port.dart';

export 'domain/permission/notification_port.dart';

/// The app-facing notification service: the port plus the permission
/// gate every real notification flow needs.
///
/// ```dart
/// final notifications = NotificationService(
///   permissions: PermissionService(),
/// );
/// if (await notifications.ensurePermission()) {
///   await notifications.showNow(id: 'welcome', title: 'Hi', body: 'You in?');
/// }
/// ```
class NotificationService {
  /// The platform adapter (or the in-memory default in tests).
  final NotificationPort port;

  /// The permission service gating delivery (FR: notifications require
  /// the notifications permission).
  final PermissionService permissions;

  NotificationService({NotificationPort? port, PermissionService? permissions})
    : port = port ?? InMemoryNotificationAdapter(),
      permissions = permissions ?? PermissionService();

  /// Requests the notification permission if undetermined; returns
  /// whether notifications may be shown. Permanently-denied returns
  /// false — the caller decides whether to route to settings.
  Future<bool> ensurePermission() async {
    // PermissionService.request resolves to a PermissionRequestResult
    // (scope + status + requestedAt); the gate reads its `.status`.
    final result = await permissions.request('notifications');
    final status = result.status;
    return status == PermissionStatus.granted ||
        status == PermissionStatus.limited;
  }

  /// Shows a notification immediately (permission-gated).
  Future<bool> showNow({
    required String id,
    required String title,
    required String body,
    String? subtitle,
    String? category,
    NotificationImportance importance = NotificationImportance.default_,
  }) async {
    if (!await ensurePermission()) return false;
    await port.show(
      PendingNotification(
        id: id,
        title: title,
        body: body,
        subtitle: subtitle,
        category: category,
        importance: importance,
      ),
    );
    return true;
  }

  /// Schedules a notification at [scheduledAt] (epoch ms;
  /// permission-gated).
  Future<bool> showScheduled({
    required String id,
    required String title,
    required String body,
    required int scheduledAt,
    String? subtitle,
    String? category,
    NotificationImportance importance = NotificationImportance.default_,
  }) async {
    if (!await ensurePermission()) return false;
    await port.show(
      PendingNotification(
        id: id,
        title: title,
        body: body,
        subtitle: subtitle,
        category: category,
        importance: importance,
        scheduledAt: scheduledAt,
      ),
    );
    return true;
  }

  /// Cancels a pending notification; returns whether one was removed.
  Future<bool> cancel(String id) => port.cancel(id);

  /// Cancels every pending notification.
  Future<void> cancelAll() => port.cancelAll();

  /// Currently pending notifications (immediate + scheduled).
  Future<List<PendingNotification>> pending() => port.pending();

  /// Delivered so far (introspection/test surface).
  Future<List<PendingNotification>> delivered() => port.delivered();
}

/// Registers the notification stack onto [getIt].
void registerNotificationDependencies(
  GetIt getIt, {
  NotificationPort? port,
  PermissionService? permissions,
}) {
  getIt
    ..registerLazySingleton<NotificationPort>(
      () => port ?? InMemoryNotificationAdapter(),
    )
    ..registerLazySingleton<NotificationService>(
      () => NotificationService(
        port: getIt<NotificationPort>(),
        permissions: permissions,
      ),
    );
}
