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
/// if (await notifications.ensurePermission(context)) {
///   await notifications.showNow(id: 'welcome', title: 'Hi', body: 'You in?');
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

  /// The ambient context forwarded to the port and the permission
  /// service; inject one to share a trace/deadline with the caller.
  final ZfaContext context;

  NotificationService({
    NotificationPort? port,
    PermissionService? permissions,
    NotificationInboxService? inbox,
    ZfaContext? context,
  }) : port = port ?? defaultNotificationPort(),
       permissions = permissions ?? PermissionService(),
       inbox = inbox,
       context = context ?? ZfaContext.root();

  /// Requests the notification permission if undetermined; returns
  /// whether notifications may be shown. Permanently-denied returns
  /// false — the caller decides whether to route to settings.
  Future<bool> ensurePermission() async {
    // PermissionService.request resolves to a PermissionRequestResult
    // (scope + status + requestedAt); the gate reads its `.status`.
    final result = await permissions.request('notifications', context);
    final status = result.valueOrNull?.status;
    return status == PermissionStatus.granted ||
        status == PermissionStatus.limited;
  }

  /// Shows a notification immediately (permission-gated); ingests it
  /// into the inbox when one is attached.
  Future<bool> showNow({
    required String id,
    required String title,
    required String body,
    String? subtitle,
    String? category,
    String? deeplink,
    Map<String, Object?> payload = const {},
    NotificationImportance importance = NotificationImportance.default_,
    List<NotificationAction> actions = const [],
  }) async {
    if (!await ensurePermission()) return false;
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
    if (shown.isErr) return false;
    await inbox?.ingest(notification);
    return true;
  }

  /// Schedules a notification at [scheduledAt] (epoch ms;
  /// permission-gated). Scheduled notifications are NOT ingested into
  /// the inbox at schedule time — the inbox (and the badge) track
  /// deliveries, so an entry appears when the notification actually
  /// reaches the user (e.g. via the tap path), not weeks early.
  Future<bool> showScheduled({
    required String id,
    required String title,
    required String body,
    required int scheduledAt,
    String? subtitle,
    String? category,
    String? deeplink,
    Map<String, Object?> payload = const {},
    NotificationImportance importance = NotificationImportance.default_,
    List<NotificationAction> actions = const [],
  }) async {
    if (!await ensurePermission()) return false;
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
    final shown = await port.show(notification, context);
    return shown.isOk;
  }

  /// The last [AppFailure] hidden by a legacy convenience wrapper
  /// ([cancel], [pending], [delivered]) — null until one fails. The
  /// `…Result` variants surface it directly.
  AppFailure? lastPortFailure;

  /// Cancels a pending notification; returns whether one was removed.
  ///
  /// Legacy shape: a port failure is recorded in [lastPortFailure] and
  /// reads as "not cancelled". Prefer [cancelResult] when the failure
  /// matters.
  Future<bool> cancel(String id) async =>
      _report(await cancelResult(id), false);

  /// [cancel] with the port's [Result] intact.
  Future<Result<bool, AppFailure>> cancelResult(String id) =>
      port.cancel(id, context);

  /// Cancels every pending notification.
  Future<void> cancelAll() async {
    await port.cancelAll(context);
  }

  /// Currently pending notifications (immediate + scheduled).
  ///
  /// Legacy shape: a port failure is recorded in [lastPortFailure] and
  /// reads as empty. Prefer [pendingResult] when the failure matters.
  Future<List<PendingNotification>> pending() async =>
      _report(await pendingResult(), const []);

  /// [pending] with the port's [Result] intact.
  Future<Result<List<PendingNotification>, AppFailure>> pendingResult() =>
      port.pending(context);

  /// Delivered so far (introspection/test surface).
  ///
  /// Legacy shape: a port failure is recorded in [lastPortFailure] and
  /// reads as empty. Prefer [deliveredResult] when the failure matters.
  Future<List<PendingNotification>> delivered() async =>
      _report(await deliveredResult(), const []);

  /// [delivered] with the port's [Result] intact.
  Future<Result<List<PendingNotification>, AppFailure>> deliveredResult() =>
      port.delivered(context);

  T _report<T>(Result<T, AppFailure> result, T fallback) {
    final failure = result.errorOrNull;
    if (failure != null) lastPortFailure = failure;
    return result.valueOrNull ?? fallback;
  }

  /// Click-to-navigate: routes a user tap through the inbox (mark read,
  /// resync the badge, report engagement) and returns the deeplink the
  /// app should navigate to. Returns null without an inbox or when the
  /// notification is unknown.
  Future<String?> handleTap(NotificationInteraction interaction) async =>
      inbox?.handleTap(interaction);
}

/// Optional factory installed by a federated platform package so apps get
/// real OS notifications without wiring the adapter by hand.
///
/// `zuraffa_notifications_macos` / `_ios` / `_android` call
/// [setPlatformNotificationPortFactory] from their `registerWith()` (which
/// Flutter runs when the app starts). Until one does, the package stays
/// pure Dart and defaults to [InMemoryNotificationAdapter] — so it tests
/// without a platform and consumers can still inject a custom
/// [NotificationPort].
NotificationPort? Function()? _platformPortFactory;

/// Called by a platform package at registration time to supply the real
/// [NotificationPort] (bridged onto its native
/// [ZuraffaNotificationsPlatform]).
void setPlatformNotificationPortFactory(NotificationPort Function() factory) {
  _platformPortFactory = factory;
}

/// The default [NotificationPort] when the caller injects none: the
/// platform package's real adapter if one registered, otherwise the
/// in-memory default.
NotificationPort defaultNotificationPort() =>
    _platformPortFactory?.call() ?? InMemoryNotificationAdapter();
