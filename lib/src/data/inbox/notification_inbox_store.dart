import 'dart:convert';
import 'dart:io';

import '../../domain/entities/inbox_notification/inbox_notification.dart';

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

  /// Removes the entry with [id]; returns whether one was removed.
  Future<bool> delete(String id);

  /// Removes every entry; returns how many were removed.
  Future<int> deleteAll();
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
  Future<bool> delete(String id) async => _entries.remove(id) != null;

  @override
  Future<int> deleteAll() async {
    final count = _entries.length;
    _entries.clear();
    return count;
  }
}

/// JSON-file store: the inbox survives restarts, deeplinks and read
/// state included. Writes are atomic (temp file + rename) so a crash
/// mid-write cannot corrupt the file.
class FileNotificationInboxStore implements NotificationInboxStore {
  /// Path of the backing JSON file (the app picks the location).
  final String path;

  FileNotificationInboxStore(this.path);

  File get _file => File(path);

  Future<Map<String, InboxNotification>> _read() async {
    if (!await _file.exists()) return {};
    final raw = jsonDecode(await _file.readAsString());
    if (raw is! Map<String, Object?>) return {};
    final entries = raw['entries'];
    if (entries is! List) return {};
    return {
      for (final entry in entries)
        if (entry is Map<String, Object?>)
          '${entry['id']}': InboxNotification.fromJson(entry),
    };
  }

  Future<void> _write(Map<String, InboxNotification> entries) async {
    final payload = jsonEncode({
      'version': 1,
      'entries': [for (final entry in entries.values) entry.toJson()],
    });
    final tmp = File('$path.tmp');
    await tmp.writeAsString(payload, flush: true);
    await tmp.rename(path);
  }

  @override
  Future<List<InboxNotification>> list() async {
    final entries = (await _read()).values.toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return List.unmodifiable(entries);
  }

  @override
  Future<InboxNotification?> get(String id) async => (await _read())[id];

  @override
  Future<void> upsert(InboxNotification entry) async {
    final entries = await _read();
    entries[entry.id] = entry;
    await _write(entries);
  }

  @override
  Future<bool> delete(String id) async {
    final entries = await _read();
    final removed = entries.remove(id) != null;
    if (removed) await _write(entries);
    return removed;
  }

  @override
  Future<int> deleteAll() async {
    final entries = await _read();
    final count = entries.length;
    if (count > 0) await _write({});
    return count;
  }
}
