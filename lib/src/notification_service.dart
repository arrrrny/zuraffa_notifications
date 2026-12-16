import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

import 'data/inbox/notification_inbox_service.dart';
import 'data/permission/in_memory_notification_adapter.dart';
import 'data/v2/notification_port_v2.dart';
import 'domain/entities/enums/notification_importance.dart';
import 'domain/permission/notification_port.dart';

export 'domain/permission/notification_port.dart';
export 'data/engagement/notification_engagement_reporter.dart';
export 'data/inbox/notification_inbox_service.dart';
export 'data/inbox/notification_inbox_store.dart';

/// The app-facing notification service: the port plus the permission
/// gate every real notification flow needs, optionally feeding the
/// profile-tab inbox so every delivered notification accumulates with
/// its deeplink.
///
/// ```dart
/// final notifications = NotificationService(
///   permissions: PermissionService(),
///   inbox: NotificationInboxService(),
/// );
/// final context = ZfaContext.root();
/// if ((await notifications.ensurePermission(context)).valueOrNull ?? false) {
///   await notifications.showNow(
///     id: 'welcome', title: 'Hi', body: 'You in?', context: context,
///   );
/// }
/// ```
class NotificationService {
  /// The platform adapter (or the in-memory default in tests).
  final NotificationPort port;

  /// The permission service gating delivery (FR: notifications require
  /// the notifications permission).
  final PermissionService permissions;

  /// The inbox delivered notifications accumulate into (null = no
  /// inbox bookkeeping).
  final NotificationInboxService? inbox;

  NotificationService({
    NotificationPort? port,
    PermissionService? permissions,
    this.inbox,
  }) : port = port ?? defaultNotificationPort(),
       permissions = permissions ?? PermissionService();

  /// Requests the notification permission if undetermined; returns
  /// whether notifications may be shown. Permanently-denied answers
  /// `Ok(false)` — the caller decides whether to route to settings.
  Future<Result<bool, AppFailure>> ensurePermission(ZfaContext context) async {
    // PermissionService.request resolves to a PermissionRequestResult
    // (scope + status + requestedAt); the gate reads its `.status`.
    final result = await permissions.request('notifications', context);
    return result.map((request) {
      final status = request.status;
      return status == PermissionStatus.granted ||
          status == PermissionStatus.limited;
    });
  }

  /// Shows a notification immediately (permission-gated); ingests it
  /// into the inbox when one is attached.
  Future<Result<void, AppFailure>> showNow({
    required String id,
    required String title,
    required String body,
    required ZfaContext context,
    String? subtitle,
    String? category,
    String? deeplink,
    Map<String, Object?> payload = const {},
    NotificationImportance importance = NotificationImportance.default_,
    List<NotificationAction> actions = const [],
  }) async {
    final permitted = await ensurePermission(context);
    if (permitted.isErr) return Result.err(permitted.errorOrNull!);
    if (permitted.valueOrNull != true) {
      return Result.err(
        AppFailure.policyDenied(
          message: 'The notifications permission is not granted.',
          code: 'notifications_permission_denied',
        ),
      );
    }
    final notification = PendingNotification(
      id: id,
      title: title,
      body: body,
      subtitle: subtitle,
      category: category,
      deeplink: deeplink,
      payload: payload,
      importance: importance,
      actions: actions,
    );
    final shown = await port.show(notification, context);
    if (shown.isErr) return shown;
    await inbox?.ingest(notification);
    return const Ok<void, AppFailure>(null);
  }

  /// Schedules a notification at [scheduledAt] (epoch ms;
  /// permission-gated). Scheduled notifications are NOT ingested into
  /// the inbox at schedule time — the inbox (and the badge) track
  /// deliveries, so an entry appears when the notification actually
  /// reaches the user (e.g. via the tap path), not weeks early.
  Future<Result<void, AppFailure>> showScheduled({
    required String id,
    required String title,
    required String body,
    required int scheduledAt,
    required ZfaContext context,
    String? subtitle,
    String? category,
    String? deeplink,
    Map<String, Object?> payload = const {},
    NotificationImportance importance = NotificationImportance.default_,
    List<NotificationAction> actions = const [],
  }) async {
    final permitted = await ensurePermission(context);
    if (permitted.isErr) return Result.err(permitted.errorOrNull!);
    if (permitted.valueOrNull != true) {
      return Result.err(
        AppFailure.policyDenied(
          message: 'The notifications permission is not granted.',
          code: 'notifications_permission_denied',
        ),
      );
    }
    final notification = PendingNotification(
      id: id,
      title: title,
      body: body,
      subtitle: subtitle,
      category: category,
      deeplink: deeplink,
      payload: payload,
      importance: importance,
      scheduledAt: scheduledAt,
      actions: actions,
    );
    return port.show(notification, context);
  }

  /// Cancels a pending notification; the result says whether one was
  /// removed.
  Future<Result<bool, AppFailure>> cancel(String id, ZfaContext context) =>
      port.cancel(id, context);

  /// Cancels every pending notification.
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) =>
      port.cancelAll(context);

  /// Currently pending notifications (immediate + scheduled).
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) => port.pending(context);

  /// Delivered so far (introspection/test surface).
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) => port.delivered(context);

  /// Click-to-navigate: routes a user tap through the inbox (mark read,
  /// resync the badge, report engagement) and returns the deeplink the
  /// app should navigate to. Returns null without an inbox or when the
  /// notification is unknown.
  Future<String?> handleTap(NotificationInteraction interaction) async =>
      inbox?.handleTap(interaction);
}

/// The process-wide platform port slot for the real OS adapter.
///
/// A federated platform package registers its adapter here from
/// `registerWith()` (Flutter runs it at app start):
///
/// ```dart
/// platformNotificationPorts.register(MethodChannelNotificationAdapter());
/// ```
///
/// Until one does, the package stays pure Dart and defaults to
/// [InMemoryNotificationAdapter] — so it tests without a platform and
/// consumers can still inject a custom [NotificationPort]. A
/// [ZfaPlatformPortRegistry] (rather than a mutable factory variable) makes
/// the state resettable: `resetForTesting()` disposes the registered port and
/// the next read starts clean.
///
/// The registered platform adapter is cached (one native bridge per
/// process), but the in-memory fallback is NOT: it carries mutable state
/// (pending/delivered entries, the badge count), so every service that falls
/// back gets its own instance instead of sharing one process-wide.
final ZfaPlatformPortRegistry<NotificationPort> platformNotificationPorts =
    ZfaPlatformPortRegistry<NotificationPort>(
      _UnregisteredNotificationPort.new,
    );

/// The registry's placeholder for "no platform adapter registered": a
/// marker with no state of its own, swapped for a fresh
/// [InMemoryNotificationAdapter] on every read.
final class _UnregisteredNotificationPort extends InMemoryNotificationAdapter {}

/// The default [NotificationPort] when the caller injects none: the
/// platform package's real adapter if one registered, otherwise a fresh
/// in-memory default.
NotificationPort defaultNotificationPort() {
  final port = platformNotificationPorts.port;
  return port is _UnregisteredNotificationPort
      ? InMemoryNotificationAdapter()
      : port;
}
