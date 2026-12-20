import 'dart:convert';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart';

import '../../domain/entities/inbox_notification/inbox_notification.dart';
import '../../domain/entities/inbox_notification/inbox_notification_read_state.dart';
import '../engagement/notification_engagement_reporter.dart';
import '../inbox/notification_inbox_store.dart';

/// Which entries [NotificationInboxService.list] returns: everything, or
/// only the entries still unread.
///
/// An explicit state instead of a `bool unreadOnly` flag: a boolean
/// parameter is a lifecycle flag the boundary proof rejects, and a named
/// filter reads at the call site (`list(filter: InboxListFilter.unread)`).
enum InboxListFilter {
  /// Every accumulated entry.
  all,

  /// Only entries whose `readAt` is still null.
  unread,
}

/// The profile-tab inbox engine: accumulates every notification the
/// user receives, tracks read/unread, keeps delete/delete-all, hands
/// the preserved deeplink back on tap (click-to-navigate), keeps the
/// OS badge count in step with the unread count, and reports the
/// engagement event back to the backend (Vendure).
///
/// Every method takes the caller's [ZfaContext] as its trailing
/// parameter and returns a typed [Result]: a store failure is an
/// `Err(AppFailure)`, never a thrown raw exception.
///
/// ```dart
/// final inbox = NotificationInboxService(
///   port: port,                       // badge count target
///   engagement: VendureEngagementReporter(
///     client: http.Client(),
///     endpoint: Uri.parse('https://shop.example.com/shop-api'),
///   ),
/// );
/// final context = ZfaContext.root();
/// await inbox.ingest(delivered, context: context); // accumulate (unread)
/// final deeplink = (await inbox.handleTap(interaction, context)).valueOrNull;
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

  /// Runs [action], mapping a thrown error to a typed `Err` so no raw
  /// exception crosses this service's boundary.
  Future<Result<T, AppFailure>> _guard<T>(Future<T> Function() action) async {
    try {
      return Ok<T, AppFailure>(await action());
    } catch (error, stackTrace) {
      return Err<T, AppFailure>(AppFailure.from(error, stackTrace));
    }
  }

  /// Accumulates a delivered notification as a new unread entry (same
  /// id replaces the entry and resets it to unread — a fresh delivery
  /// is a fresh chance to engage). Resyncs the badge.
  Future<Result<InboxNotification, AppFailure>> ingest(
    PendingNotification notification, {
    int? receivedAt,
    required ZfaContext context,
  }) => _guard(() async {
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
    await _syncBadge(context);
    return entry;
  });

  /// Entries for the profile tab, newest first; [filter] narrows to the
  /// unread ones.
  Future<Result<List<InboxNotification>, AppFailure>> list({
    InboxListFilter filter = InboxListFilter.all,
    required ZfaContext context,
  }) => _guard(() async {
    final entries = await store.list();
    return filter == InboxListFilter.unread
        ? entries.where((entry) => entry.readAt == null).toList()
        : entries;
  });

  Future<int> _unreadCount() async =>
      (await store.list()).where((entry) => entry.readAt == null).length;

  /// How many entries are still unread (the badge count's source).
  Future<Result<int, AppFailure>> unreadCount(ZfaContext context) =>
      _guard(_unreadCount);

  /// Marks [id] read (stamps readAt) and resyncs the badge; returns the
  /// entry, or null when the id is unknown.
  Future<Result<InboxNotification?, AppFailure>> markRead(
    String id,
    ZfaContext context,
  ) => _guard(
    () => _setReadAt(id, DateTime.now().millisecondsSinceEpoch, context),
  );

  /// Marks [id] unread (clears readAt) and resyncs the badge.
  Future<Result<InboxNotification?, AppFailure>> markUnread(
    String id,
    ZfaContext context,
  ) => _guard(() => _setReadAt(id, null, context));

  Future<InboxNotification?> _setReadAt(
    String id,
    int? readAt,
    ZfaContext context,
  ) async {
    final entry = await store.get(id);
    if (entry == null) return null;
    final updated = entry.copyWithReadAt(readAt);
    await store.upsert(updated);
    await _syncBadge(context);
    return updated;
  }

  /// Marks every entry read; returns how many flipped. Delegates to
  /// the store so file-backed stores flip the whole batch in one
  /// write instead of n full-file rewrites.
  Future<Result<int, AppFailure>> markAllRead(ZfaContext context) =>
      _guard(() async {
        final count = await store.markAllRead(
          DateTime.now().millisecondsSinceEpoch,
        );
        await _syncBadge(context);
        return count;
      });

  /// Deletes one entry; returns whether one was removed.
  Future<Result<bool, AppFailure>> delete(String id, ZfaContext context) =>
      _guard(() async {
        final removed = await store.delete(id);
        if (removed) await _syncBadge(context);
        return removed;
      });

  /// Deletes every entry; returns how many were removed.
  Future<Result<int, AppFailure>> deleteAll(ZfaContext context) =>
      _guard(() async {
        final count = await store.deleteAll();
        await _syncBadge(context);
        return count;
      });

  /// The preserved deeplink for [id] (null when unknown or none) — a
  /// lookup with no read side effects.
  Future<Result<String?, AppFailure>> deeplinkFor(
    String id,
    ZfaContext context,
  ) => _guard(() async => (await store.get(id))?.deeplink);

  /// Click-to-navigate: returns the entry's preserved deeplink for the
  /// app to route, marks the entry read, resyncs the badge, and fires
  /// the `opened` engagement event — but only for the default action
  /// (the notification body); a custom action button is not an
  /// `opened`, and a swipe-dismiss never reaches Dart (the native
  /// side filters it). Unknown ids return null and report nothing. A
  /// failing engagement report never blocks the navigation.
  Future<Result<String?, AppFailure>> handleTap(
    NotificationInteraction interaction,
    ZfaContext context,
  ) => _guard(() async {
    final entry = await store.get(interaction.notificationId);
    if (entry == null) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (entry.readAt == null) {
      await store.upsert(entry.copyWithReadAt(now));
      await _syncBadge(context);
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
  });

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
  Future<Result<InboxReconciliation, AppFailure>> reconcile(
    Iterable<InboxNotification> remote, {
    Iterable<String> removedIds = const [],
    required ZfaContext context,
  }) => _guard(() async {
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

    if (toWrite.isNotEmpty || removed > 0) await _syncBadge(context);

    return InboxReconciliation(
      added: added,
      addedUnread: addedUnread,
      contentUpdated: contentUpdated,
      markedRead: markedRead,
      readAtAdjusted: readAtAdjusted,
      removed: removed,
    );
  });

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

  /// Best-effort badge resync after a mutation: a failed badge update
  /// must not fail the mutation that already landed in the store.
  Future<void> _syncBadge(ZfaContext context) async {
    if (port == null) return;
    await syncBadge(context);
  }

  /// Pushes the current unread count to the OS badge.
  Future<Result<void, AppFailure>> syncBadge(ZfaContext context) async {
    final target = port;
    if (target == null) return const Ok<void, AppFailure>(null);
    final unread = await _guard(_unreadCount);
    if (unread.isErr) return Err(unread.errorOrNull!);
    return target.setBadgeCount(unread.valueOrNull!, context);
  }

  Future<void> _reportEngagement(NotificationEngagementEvent event) async {
    final tolerant = _faultTolerant;
    if (tolerant == null) return;
    await tolerant.report(event);
    engagementFailures = tolerant.failures;
  }
}
