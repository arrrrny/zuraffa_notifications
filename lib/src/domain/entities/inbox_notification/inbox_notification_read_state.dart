import 'inbox_notification.dart';

/// Read-state transitions for [InboxNotification].
///
/// Hand-written rather than Zorphy-generated so it survives regeneration,
/// and on the entity so every consumer shares ONE implementation: the
/// inbox engine, its stores, and any app plugging its own
/// `NotificationInboxStore` all need to move an entry between read and
/// unread, and all need to be able to *clear* a stamp.
extension InboxNotificationReadState on InboxNotification {
  /// This entry with its read state set to [readAt] (null = unread).
  ///
  /// The generated `copyWith` skips null arguments by design, so
  /// `copyWith(readAt: null)` cannot clear a stamp — this rebuilds the
  /// entry field-by-field instead, which is why it lives here rather than
  /// being spelled out at each call site.
  InboxNotification copyWithReadAt(int? readAt) {
    if (readAt == this.readAt) return this;
    return InboxNotification.fromTrusted(
      id: id,
      title: title,
      body: body,
      subtitle: subtitle,
      category: category,
      deeplink: deeplink,
      payload: payload,
      importance: importance,
      receivedAt: receivedAt,
      readAt: readAt,
    );
  }

  /// This entry marked read at [readAt], or unchanged when already read.
  InboxNotification markedReadAt(int readAt) =>
      this.readAt == null ? copyWithReadAt(readAt) : this;
}
