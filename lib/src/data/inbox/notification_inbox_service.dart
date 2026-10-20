import '../../domain/entities/inbox_notification/inbox_notification.dart';
import '../../domain/permission/notification_port.dart';
import '../engagement/notification_engagement_reporter.dart';
import '../inbox/notification_inbox_store.dart';
import '../v2/notification_port_v2.dart';

/// The profile-tab inbox engine: accumulates every notification the
/// user receives, tracks read/unread, keeps delete/delete-all, hands
/// the preserved deeplink back on tap (click-to-navigate), keeps the
/// OS badge count in step with the unread count, and reports the
/// engagement event back to the backend (Vendure).
///
/// ```dart
/// final inbox = NotificationInboxService(
///   port: port,                       // badge count target
///   engagement: VendureEngagementReporter(
///     client: http.Client(),
///     endpoint: Uri.parse('https://shop.example.com/shop-api'),
///   ),
/// );
/// await inbox.ingest(delivered);      // accumulate (unread)
/// final deeplink = await inbox.handleTap(interaction); // navigate + read + badge + engagement
/// ```
class NotificationInboxService {
  /// Where entries live (in-memory by default; file/SQLite-backed for
  /// persistence).
  final NotificationInboxStore store;

  /// The port whose badge count follows the unread count (null = no
  /// badge sync).
  final NotificationPort? port;

  /// How many engagement reports failed — visible for observability
  /// without breaking the navigation that triggered them.
  int engagementFailures = 0;

  final FaultTolerantEngagementReporter? _faultTolerant;

  NotificationInboxService({
    NotificationInboxStore? store,
    this.port,
    NotificationEngagementReporter? engagement,
  }) : store = store ?? InMemoryNotificationInboxStore(),
       _faultTolerant = engagement == null
           ? null
           : FaultTolerantEngagementReporter(engagement);

  /// Accumulates a delivered notification as a new unread entry (same
  /// id replaces the entry and resets it to unread — a fresh delivery
  /// is a fresh chance to engage). Resyncs the badge.
  Future<InboxNotification> ingest(
    PendingNotification notification, {
    int? receivedAt,
  }) async {
    final entry = InboxNotification(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      subtitle: notification.subtitle,
      category: notification.category,
      deeplink: notification.deeplink,
      payload: notification.payload,
      importance: notification.importance,
      receivedAt: receivedAt ?? DateTime.now().millisecondsSinceEpoch,
      readAt: null,
    );
    await store.upsert(entry);
    await syncBadge();
    return entry;
  }

  /// Entries for the profile tab, newest first; [unreadOnly] filters to
  /// the unread ones.
  Future<List<InboxNotification>> list({bool unreadOnly = false}) async {
    final entries = await store.list();
    return unreadOnly
        ? entries.where((entry) => entry.readAt == null).toList()
        : entries;
  }

  /// How many entries are still unread (the badge count's source).
  Future<int> unreadCount() async =>
      (await store.list()).where((entry) => entry.readAt == null).length;

  /// Marks [id] read (stamps readAt) and resyncs the badge; returns the
  /// entry, or null when the id is unknown.
  Future<InboxNotification?> markRead(String id) =>
      _setReadAt(id, DateTime.now().millisecondsSinceEpoch);

  /// Marks [id] unread (clears readAt) and resyncs the badge.
  Future<InboxNotification?> markUnread(String id) => _setReadAt(id, null);

  Future<InboxNotification?> _setReadAt(String id, int? readAt) async {
    final entry = await store.get(id);
    if (entry == null) return null;
    // copyWith skips nulls by design, so clearing readAt needs a
    // reconstruction rather than a copyWith(readAt: null).
    final updated = readAt == null
        ? InboxNotification(
            id: entry.id,
            title: entry.title,
            body: entry.body,
            subtitle: entry.subtitle,
            category: entry.category,
            deeplink: entry.deeplink,
            payload: entry.payload,
            importance: entry.importance,
            receivedAt: entry.receivedAt,
            readAt: null,
          )
        : entry.copyWith(readAt: readAt);
    await store.upsert(updated);
    await syncBadge();
    return updated;
  }

  /// Marks every entry read; returns how many flipped. Delegates to
  /// the store so file-backed stores flip the whole batch in one
  /// write instead of n full-file rewrites.
  Future<int> markAllRead() async {
    final count = await store.markAllRead(
      DateTime.now().millisecondsSinceEpoch,
    );
    await syncBadge();
    return count;
  }

  /// Deletes one entry; returns whether one was removed.
  Future<bool> delete(String id) async {
    final removed = await store.delete(id);
    if (removed) await syncBadge();
    return removed;
  }

  /// Deletes every entry; returns how many were removed.
  Future<int> deleteAll() async {
    final count = await store.deleteAll();
    await syncBadge();
    return count;
  }

  /// The preserved deeplink for [id] (null when unknown or none) — a
  /// lookup with no read side effects.
  Future<String?> deeplinkFor(String id) async =>
      (await store.get(id))?.deeplink;

  /// Click-to-navigate: returns the entry's preserved deeplink for the
  /// app to route, marks the entry read, resyncs the badge, and fires
  /// the `opened` engagement event — but only for the default action
  /// (the notification body); a custom action button is not an
  /// `opened`, and a swipe-dismiss never reaches Dart (the native
  /// side filters it). Unknown ids return null and report nothing. A
  /// failing engagement report never blocks the navigation.
  Future<String?> handleTap(NotificationInteraction interaction) async {
    final entry = await store.get(interaction.notificationId);
    if (entry == null) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (entry.readAt == null) {
      await store.upsert(entry.copyWith(readAt: now));
      await syncBadge();
    }
    if (interaction.actionId == 'default') {
      await _reportEngagement(
        NotificationEngagementEvent(
          notificationId: entry.id,
          deeplink: entry.deeplink,
          action: NotificationEngagementAction.opened,
          timestamp: interaction.timestamp,
          payload: entry.payload,
        ),
      );
    }
    return entry.deeplink;
  }

  /// Pushes the current unread count to the OS badge.
  Future<void> syncBadge() async {
    final target = port;
    if (target == null) return;
    await target.setBadgeCount(await unreadCount());
  }

  Future<void> _reportEngagement(NotificationEngagementEvent event) async {
    final tolerant = _faultTolerant;
    if (tolerant == null) return;
    await tolerant.report(event);
    engagementFailures = tolerant.failures;
  }
}
