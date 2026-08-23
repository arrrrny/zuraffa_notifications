import '../../domain/entities/enums/notification_importance.dart';

/// A notification prepared for delivery.
class PendingNotification {
  /// Caller-chosen identifier (idempotent show).
  final String id;

  /// Notification title.
  final String title;

  /// Notification body text.
  final String body;

  /// Optional subtitle.
  final String? subtitle;

  /// Optional category for grouping.
  final String? category;

  /// Delivery importance.
  final NotificationImportance importance;

  /// Optional epoch-ms when the notification should fire (null = now).
  final int? scheduledAt;

  const PendingNotification({
    required this.id,
    required this.title,
    required this.body,
    this.subtitle,
    this.category,
    this.importance = NotificationImportance.default_,
    this.scheduledAt,
  });
}

/// The technology-agnostic local-notification contract.
///
/// Consumers program against this port; platform adapters
/// (zuraffa_notifications_android/ios/…) implement it. The default
/// [InMemoryNotificationAdapter] records everything so notification
/// logic tests in pure Dart.
abstract class NotificationPort {
  /// Shows (or schedules, when [notification.scheduledAt] is set) a
  /// notification. Same id overwrites the pending notification.
  Future<void> show(PendingNotification notification);

  /// Cancels the pending notification with [id]; returns whether one was
  /// removed.
  Future<bool> cancel(String id);

  /// Cancels every pending notification.
  Future<void> cancelAll();

  /// All currently pending notifications (immediate + scheduled).
  Future<List<PendingNotification>> pending();

  /// Notifications delivered so far (test/introspection surface).
  Future<List<PendingNotification>> delivered();
}
