import 'dart:convert';
import 'dart:io';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../domain/entities/inbox_notification/inbox_notification.dart';
import '../../domain/entities/inbox_notification/inbox_notification_read_state.dart';

/// The outcome of reconciling the inbox against an authoritative remote
/// list, so the caller can decide what to surface (an app-start banner
/// for [addedUnread]) without re-diffing the inbox itself.
class InboxReconciliation {
  /// Remote entries the inbox had never seen.
  final int added;

  /// How many of [added] arrived unread.
  final int addedUnread;

  /// Existing entries whose remote content differed and was applied.
  final int contentUpdated;

  /// Existing entries flipped unread → read because the remote copy
  /// was read (the user read it on another device).
  final int markedRead;

  /// Existing read entries whose `readAt` stamp was moved earlier
  /// (monotonic merge of two non-null stamps).
  final int readAtAdjusted;

  /// Explicit tombstones ([NotificationInboxService.reconcile]'s
  /// `removedIds`) that existed and were deleted.
  final int removed;

  const InboxReconciliation({
    this.added = 0,
    this.addedUnread = 0,
    this.contentUpdated = 0,
    this.markedRead = 0,
    this.readAtAdjusted = 0,
    this.removed = 0,
  });

  /// Nothing changed — the local inbox already matched the remote list.
  bool get isEmpty =>
      added == 0 &&
      contentUpdated == 0 &&
      markedRead == 0 &&
      readAtAdjusted == 0 &&
      removed == 0;

  /// New unread notifications arrived, so the app should surface them.
  bool get hasNewUnread => addedUnread > 0;

  @override
  String toString() =>
      'InboxReconciliation(added: $added, addedUnread: $addedUnread, '
      'contentUpdated: $contentUpdated, markedRead: $markedRead, '
      'readAtAdjusted: $readAtAdjusted, removed: $removed)';
}

/// The inbox persistence seam: where accumulated notifications live.
///
/// The default [InMemoryNotificationInboxStore] keeps everything in
/// memory; [FileNotificationInboxStore] persists the inbox as a JSON
/// file so entries (and their deeplinks and read state) survive
/// restarts. Apps plug their own store (SQLite, hive, …) the same way.
abstract class NotificationInboxStore {
  /// Every entry, newest first (highest receivedAt wins).
  Future<List<InboxNotification>> list();

  /// The entry with [id], or null.
  Future<InboxNotification?> get(String id);

  /// Inserts or replaces [entry].
  Future<void> upsert(InboxNotification entry);

  /// Inserts or replaces every entry in [entries].
  ///
  /// Stores that can persist a batch in one pass override this — a
  /// startup sync of N entries must not mean N full-store rewrites.
  Future<void> upsertAll(Iterable<InboxNotification> entries) async {
    for (final entry in entries) {
      await upsert(entry);
    }
  }

  /// Removes the entry with [id]; returns whether one was removed.
  Future<bool> delete(String id);

  /// Removes every entry; returns how many were removed.
  Future<int> deleteAll();

  /// Stamps [readAt] on every unread entry; returns how many flipped.
  ///
  /// The default walks [list]/[upsert] (n writes); stores that can
  /// flip everything in one pass override this — the file store does,
  /// as a single read + write instead of n full-file rewrites.
  Future<int> markAllRead(int readAt) async {
    var count = 0;
    for (final entry in await list()) {
      if (entry.readAt != null) continue;
      await upsert(entry.copyWithReadAt(readAt));
      count++;
    }
    return count;
  }
}

/// Pure-Dart default store: everything in memory, nothing persisted.
class InMemoryNotificationInboxStore implements NotificationInboxStore {
  final Map<String, InboxNotification> _entries = {};

  @override
  Future<List<InboxNotification>> list() async {
    final entries = _entries.values.toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return List.unmodifiable(entries);
  }

  @override
  Future<InboxNotification?> get(String id) async => _entries[id];

  @override
  Future<void> upsert(InboxNotification entry) async {
    _entries[entry.id] = entry;
  }

  @override
  Future<void> upsertAll(Iterable<InboxNotification> entries) async {
    for (final entry in entries) {
      _entries[entry.id] = entry;
    }
  }

  @override
  Future<bool> delete(String id) async => _entries.remove(id) != null;

  @override
  Future<int> deleteAll() async {
    final count = _entries.length;
    _entries.clear();
    return count;
  }

  @override
  Future<int> markAllRead(int readAt) async {
    var count = 0;
    for (final id in _entries.keys.toList()) {
      final entry = _entries[id]!;
      if (entry.readAt != null) continue;
      _entries[id] = entry.copyWithReadAt(readAt);
      count++;
    }
    return count;
  }
}

/// JSON-file store: the inbox survives restarts, deeplinks and read
/// state included. Writes are atomic (temp file + rename) so a crash
/// mid-write cannot corrupt the file, and mutations are serialized so
/// a concurrent ingest cannot interleave between one mutation's read
/// and write.
class FileNotificationInboxStore implements NotificationInboxStore {
  /// Path of the backing JSON file (the app picks the location).
  final String path;

  FileNotificationInboxStore(this.path);

  File get _file => File(path);

  /// The tail of the mutation chain — every write runs after the
  /// previous one settled, so read-modify-write pairs never overlap.
  Future<void> _mutations = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final run = _mutations.then((_) => action());
    // Keep the chain alive even when an action fails.
    _mutations = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<_InboxContents> _read() async {
    if (!await _file.exists()) return _InboxContents({}, const []);
    final Object? raw;
    try {
      raw = jsonDecode(await _file.readAsString());
    } on FormatException {
      // Corrupt/truncated file (hand edit, disk-full mid-write):
      // start over rather than poison every op with a throw —
      // showNow would fail after the OS notification already posted.
      return _InboxContents({}, const []);
    }
    if (raw is! Map<String, Object?>) return _InboxContents({}, const []);
    final entries = raw['entries'];
    if (entries is! List) return _InboxContents({}, const []);
    final parsed = <String, InboxNotification>{};
    final unparsed = <Map<String, Object?>>[];
    for (final entry in entries) {
      if (entry is! Map<String, Object?>) continue;
      // v7 persisted NotificationImportance.default_ as "default"; the v8
      // boundary codec resolves enums by Enum.name ("default_") only, so
      // without normalization every v7 entry fails to decode.
      final normalized = entry['importance'] == 'default'
          ? <String, Object?>{...entry, 'importance': 'default_'}
          : entry;
      final decoded = InboxNotification.fromWire(
        normalized,
        mode: ZorphyWireMode.strict,
      ).valueOrNull;
      if (decoded != null) {
        parsed[decoded.id] = decoded;
      } else {
        // Keep what this version cannot read: the next write must not
        // erase it (an upgrade is not a deletion).
        unparsed.add(entry);
      }
    }
    return _InboxContents(parsed, unparsed);
  }

  Future<void> _write(
    Map<String, InboxNotification> entries, {
    List<Map<String, Object?>> unparsed = const [],
  }) async {
    final payload = jsonEncode({
      'version': 1,
      'entries': [
        for (final entry in entries.values) entry.toWire(),
        ...unparsed,
      ],
    });
    final tmp = File('$path.tmp');
    await tmp.writeAsString(payload, flush: true);
    await tmp.rename(path);
  }

  @override
  Future<List<InboxNotification>> list() async {
    final entries = (await _read()).entries.values.toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return List.unmodifiable(entries);
  }

  @override
  Future<InboxNotification?> get(String id) async =>
      (await _read()).entries[id];

  @override
  Future<void> upsert(InboxNotification entry) => _serialized(() async {
    final contents = await _read();
    contents.entries[entry.id] = entry;
    await _write(
      contents.entries,
      unparsed: contents.unparsedWithout({entry.id}),
    );
  });

  @override
  Future<void> upsertAll(Iterable<InboxNotification> entries) =>
      _serialized(() async {
        final incoming = entries.toList(growable: false);
        if (incoming.isEmpty) return;
        // One read + one write for the whole batch, for the same reason
        // markAllRead does: N entries must not mean N full-file rewrites.
        final contents = await _read();
        final ids = <String>{};
        for (final entry in incoming) {
          contents.entries[entry.id] = entry;
          ids.add(entry.id);
        }
        await _write(contents.entries, unparsed: contents.unparsedWithout(ids));
      });

  @override
  Future<bool> delete(String id) => _serialized(() async {
    final contents = await _read();
    final removed = contents.entries.remove(id) != null;
    final kept = contents.unparsedWithout({id});
    final rawRemoved = kept.length != contents.unparsed.length;
    if (removed || rawRemoved) {
      await _write(contents.entries, unparsed: kept);
    }
    return removed || rawRemoved;
  });

  @override
  Future<int> deleteAll() => _serialized(() async {
    final contents = await _read();
    final count = contents.entries.length;
    // An explicit delete-all clears unreadable entries too.
    if (count > 0 || contents.unparsed.isNotEmpty) await _write({});
    return count;
  });

  @override
  Future<int> markAllRead(int readAt) => _serialized(() async {
    // One read + one write for the whole batch — n entries flipped
    // must not mean n full-file rewrite cycles.
    final contents = await _read();
    var count = 0;
    for (final id in contents.entries.keys) {
      final entry = contents.entries[id]!;
      if (entry.readAt != null) continue;
      contents.entries[id] = entry.copyWithReadAt(readAt);
      count++;
    }
    if (count > 0) {
      await _write(contents.entries, unparsed: contents.unparsed);
    }
    return count;
  });
}

/// Parsed inbox file: the decoded entries plus the raw entries the
/// boundary codec rejected, carried through every write verbatim so an
/// upgrade never deletes what it could not read.
class _InboxContents {
  final Map<String, InboxNotification> entries;
  final List<Map<String, Object?>> unparsed;

  const _InboxContents(this.entries, this.unparsed);

  /// The raw entries not claimed by [ids] (an upsert/delete of an id owns
  /// its entry from now on, so the stale raw copy must not linger).
  List<Map<String, Object?>> unparsedWithout(Set<String> ids) => ids.isEmpty
      ? unparsed
      : [
          for (final raw in unparsed)
            if (!ids.contains(raw['id'])) raw,
        ];
}
