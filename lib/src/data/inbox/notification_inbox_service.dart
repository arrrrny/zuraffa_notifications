import 'dart:convert';

import 'package:zuraffa_core/zuraffa_core.dart';

import '../../domain/entities/inbox_notification/inbox_notification.dart';
import '../../domain/entities/inbox_notification/inbox_notification_read_state.dart';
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

  /// The ambient context forwarded to the [NotificationPort] (the badge
  /// sync is the only port call this engine makes).
  final ZfaContext context;

  NotificationInboxService({
    NotificationInboxStore? store,
    this.port,
    NotificationEngagementReporter? engagement,
    ZfaContext? context,
  }) : store = store ?? InMemoryNotificationInboxStore(),
       context = context ?? ZfaContext.root(),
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
    final entry = InboxNotification.fromTrusted(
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
    final updated = entry.copyWithReadAt(readAt);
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
      await store.upsert(entry.copyWithReadAt(now));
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

  /// Reconciles the inbox against an authoritative remote list — the
  /// shape a server-backed inbox needs when it syncs on every app start.
  ///
  /// This is deliberately NOT [ingest]: [ingest] means "a notification
  /// just arrived here", so a re-delivery of the same id is a fresh
  /// delivery and resets to unread. [reconcile] means "the remote list
  /// describes what exists", so it converges instead of re-delivering:
  ///
  /// - an id the inbox has never seen is inserted (read state = remote's);
  /// - a known id takes the remote *content* (an operator's edit is
  ///   canonical) while its **read state is monotonic**: an entry is read
  ///   when either copy is read. A locally-read entry is therefore never
  ///   resurrected as unread by a stale remote copy, and the badge never
  ///   re-inflates on the next launch;
  /// - an id missing from [remote] is left alone — absence from one page
  ///   of a paginated sync is not a deletion. Pass explicit
  ///   [removedIds] (server tombstones) to converge deletions.
  ///
  /// Returns an [InboxReconciliation] describing what changed.
  Future<InboxReconciliation> reconcile(
    Iterable<InboxNotification> remote, {
    Iterable<String> removedIds = const [],
  }) async {
    final local = {for (final entry in await store.list()) entry.id: entry};
    final tombstones = removedIds.toSet();
    final toWrite = <InboxNotification>[];

    var added = 0;
    var addedUnread = 0;
    var contentUpdated = 0;
    var markedRead = 0;
    var readAtAdjusted = 0;

    for (final entry in remote) {
      tombstones.remove(entry.id);
      final existing = local[entry.id];

      if (existing == null) {
        toWrite.add(entry);
        added++;
        if (entry.readAt == null) addedUnread++;
        continue;
      }

      final readAt = _firstRead(existing.readAt, entry.readAt);
      final contentChanged = !_sameContent(existing, entry);
      if (contentChanged) contentUpdated++;
      if (existing.readAt == null && readAt != null) {
        markedRead++;
      } else if (existing.readAt != null &&
          readAt != null &&
          readAt != existing.readAt) {
        readAtAdjusted++;
      }

      if (!contentChanged && readAt == existing.readAt) continue;
      toWrite.add(
        contentChanged
            ? entry.copyWithReadAt(readAt)
            : existing.copyWithReadAt(readAt),
      );
    }

    if (toWrite.isNotEmpty) await store.upsertAll(toWrite);

    var removed = 0;
    for (final id in tombstones) {
      if (await store.delete(id)) removed++;
    }

    if (toWrite.isNotEmpty || removed > 0) await syncBadge();

    return InboxReconciliation(
      added: added,
      addedUnread: addedUnread,
      contentUpdated: contentUpdated,
      markedRead: markedRead,
      readAtAdjusted: readAtAdjusted,
      removed: removed,
    );
  }

  /// The read timestamp that survives a merge of both copies: the
  /// earliest one, because that is when the entry was first read.
  static int? _firstRead(int? local, int? remote) {
    if (local == null) return remote;
    if (remote == null) return local;
    return local <= remote ? local : remote;
  }

  /// Whether two entries carry the same content — everything except the
  /// read state, which is merged separately.
  static bool _sameContent(InboxNotification a, InboxNotification b) =>
      a.title == b.title &&
      a.body == b.body &&
      a.subtitle == b.subtitle &&
      a.category == b.category &&
      a.deeplink == b.deeplink &&
      a.importance == b.importance &&
      a.receivedAt == b.receivedAt &&
      _payloadKey(a.payload) == _payloadKey(b.payload);

  /// Canonical, order-independent key for a payload, so a rebuilt but
  /// equal payload does not read as a content change. (A Dart list or
  /// map compares by identity, so payloads are compared by encoding.)
  static String _payloadKey(Map<String, Object?> payload) {
    final keys = payload.keys.toList()..sort();
    return keys.map((key) => '$key=${jsonEncode(payload[key])}').join('\u0000');
  }

  /// Pushes the current unread count to the OS badge.
  Future<void> syncBadge() async {
    final target = port;
    if (target == null) return;
    await target.setBadgeCount(await unreadCount(), context);
  }

  Future<void> _reportEngagement(NotificationEngagementEvent event) async {
    final tolerant = _faultTolerant;
    if (tolerant == null) return;
    await tolerant.report(event);
    engagementFailures = tolerant.failures;
  }
}
