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
  /// The generated `copyWith` distinguishes "argument omitted" from
  /// "explicit null" with a sentinel default, so `copyWith(readAt: null)`
  /// really clears the stamp. This wrapper keeps that one call site shared
  /// by the inbox engine, its stores and every app plugging its own
  /// `NotificationInboxStore`.
  InboxNotification copyWithReadAt(int? readAt) {
    if (readAt == this.readAt) return this;
    return copyWith(readAt: readAt);
  }

  /// This entry marked read at [readAt], or unchanged when already read.
  InboxNotification markedReadAt(int readAt) =>
      this.readAt == null ? copyWithReadAt(readAt) : this;
}
