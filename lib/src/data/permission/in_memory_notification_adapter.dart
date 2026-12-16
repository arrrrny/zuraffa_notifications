import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart';

/// Pure-Dart default adapter: an in-memory notification scheduler +
/// delivery log (the seams tests drive).
class InMemoryNotificationAdapter extends NotificationPort {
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

  static const ZfaPlatformCallGuard _guard = ZfaPlatformCallGuard();

  /// Runs [body] under [context]: a cancelled/expired context answers its
  /// typed failure instead of throwing.
  Future<Result<T, AppFailure>> _run<T>(
    ZfaContext context,
    FutureOr<T> Function() body,
  ) => _guard.run(() async => body(), context: context);

  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) {
    return _run(context, () async {
      final scheduledAt = notification.scheduledAt;
      if (scheduledAt == null) {
        // Immediate notifications deliver straight away (nothing pending);
        // scheduled ones stay pending until [deliverDue] runs.
        await _deliver(notification);
      } else {
        _pending[notification.id] = notification;
      }
    });
  }

  @override
  Future<Result<bool, AppFailure>> cancel(String id, ZfaContext context) =>
      _run(context, () => _pending.remove(id) != null);

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) =>
      _run(context, _pending.clear);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) => _run(context, () => List.unmodifiable(_pending.values));

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) => _run(context, () => List.unmodifiable(deliveredLog));

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) => _run(context, () => badgeCount = count);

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
