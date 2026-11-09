import '../../domain/entities/enums/notification_importance.dart';
import '../entities/notification_action/notification_action.dart';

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

  /// Optional deeplink the app navigates to when the notification is
  /// tapped (preserved verbatim in the inbox entry).
  final String? deeplink;

  /// Optional app-defined payload carried with the notification.
  final Map<String, Object?> payload;

  /// Delivery importance.
  final NotificationImportance importance;

  /// Optional epoch-ms when the notification should fire (null = now).
  final int? scheduledAt;

  /// Action buttons (and text-input quick replies) the notification
  /// presents (empty = none).
  final List<NotificationAction> actions;

  const PendingNotification({
    required this.id,
    required this.title,
    required this.body,
    this.subtitle,
    this.category,
    this.deeplink,
    this.payload = const {},
    this.importance = NotificationImportance.default_,
    this.scheduledAt,
    this.actions = const [],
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

  /// Sets the app badge count (the iOS/Android launcher count a user
  /// changes by reading notifications). On the in-memory default this
  /// only records the value; platform adapters forward it to the OS.
  Future<void> setBadgeCount(int count);
}
