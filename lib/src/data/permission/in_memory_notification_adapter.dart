import 'package:zuraffa_core/zuraffa_core.dart';

import '../../domain/permission/notification_port.dart';

/// Pure-Dart default adapter: an in-memory notification scheduler +
/// delivery log (the seams tests drive).
class InMemoryNotificationAdapter implements NotificationPort {
  /// Delivered notifications in delivery order.
  final List<PendingNotification> deliveredLog = [];

  /// Function deciding whether a notification passes (simulates OS
  /// gating); default lets everything through.
  bool Function(PendingNotification notification) deliverable = (_) => true;

  /// Callback invoked on each delivery.
  void Function(PendingNotification notification)? onDelivered;

  final Map<String, PendingNotification> _pending = {};

  /// The last badge count set through [setBadgeCount].
  int badgeCount = 0;

  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    final scheduledAt = notification.scheduledAt;
    if (scheduledAt == null) {
      // Immediate notifications deliver straight away (nothing pending);
      // scheduled ones stay pending until [deliverDue] runs.
      await _deliver(notification);
      return const Ok<void, AppFailure>(null);
    }
    _pending[notification.id] = notification;
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<bool, AppFailure>> cancel(String id, ZfaContext context) async {
    context.throwIfCancelled();
    return Ok(_pending.remove(id) != null);
  }

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async {
    context.throwIfCancelled();
    _pending.clear();
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    return Ok(List.unmodifiable(_pending.values));
  }

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    return Ok(List.unmodifiable(deliveredLog));
  }

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    badgeCount = count;
    return const Ok<void, AppFailure>(null);
  }

  /// Delivers every pending notification whose scheduledAt has passed
  /// [now] (epoch ms) — the scheduler tick a platform adapter maps to its
  /// OS callback.
  Future<int> deliverDue(int now) async {
    final due = _pending.values
        .where((notification) => notification.scheduledAt != null)
        .where((notification) => notification.scheduledAt! <= now)
        .toList(growable: false);
    for (final notification in due) {
      _pending.remove(notification.id);
      await _deliver(notification);
    }
    return due.length;
  }

  Future<void> _deliver(PendingNotification notification) async {
    if (!deliverable(notification)) return;
    deliveredLog.add(notification);
    onDelivered?.call(notification);
  }
}
