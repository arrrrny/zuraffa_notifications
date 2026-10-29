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
  Future<void> show(PendingNotification notification) async {
    final scheduledAt = notification.scheduledAt;
    if (scheduledAt == null) {
      // Immediate notifications deliver straight away (nothing pending);
      // scheduled ones stay pending until [deliverDue] runs.
      await _deliver(notification);
      return;
    }
    _pending[notification.id] = notification;
  }

  @override
  Future<bool> cancel(String id) async {
    return _pending.remove(id) != null;
  }

  @override
  Future<void> cancelAll() async {
    _pending.clear();
  }

  @override
  Future<List<PendingNotification>> pending() async {
    return List.unmodifiable(_pending.values);
  }

  @override
  Future<List<PendingNotification>> delivered() async {
    return List.unmodifiable(deliveredLog);
  }

  @override
  Future<void> setBadgeCount(int count) async {
    badgeCount = count;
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
