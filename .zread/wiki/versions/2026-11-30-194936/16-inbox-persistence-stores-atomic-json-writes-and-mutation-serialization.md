The inbox accumulates every notification a user receives, together with its deeplink and read state, and that accumulation must survive process death without ever corrupting itself under concurrent load. This page dissects the persistence seam behind the inbox engine — the abstract `NotificationInboxStore` contract, its in-memory default, and the file-backed implementation whose two defining guarantees are **atomic writes** (a crash mid-write cannot leave a half-written file) and **mutation serialization** (a concurrent ingest cannot interleave between one mutation's read and its write). The scope here is strictly the storage layer; the reconciliation semantics that sit above it belong to [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization), and the in-memory testing adapters are covered in [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing).

## The Persistence Seam

The store is a hexagonal port: the inbox engine depends on an abstract `NotificationInboxStore`, and the concrete persistence technology is a replaceable adapter. The contract is deliberately small — `list`, `get`, `upsert`, `upsertAll`, `delete`, `deleteAll`, and `markAllRead` — so an application can swap the JSON file for SQLite, Hive, or any other backend without touching the engine. Two implementations ship in the package: `InMemoryNotificationInboxStore`, the pure-Dart default that keeps everything in a `Map` and persists nothing, and `FileNotificationInboxStore`, which serializes the inbox to a JSON document so entries, deeplinks, and read state survive restarts. The engine selects the in-memory store when no store is injected, which is why the default constructor reads `store ?? InMemoryNotificationInboxStore()`.

```mermaid
classDiagram
    class NotificationInboxStore {
        <<abstract>>
        +list() Future~List~InboxNotification
        +get(id) Future~InboxNotification~
        +upsert(entry) Future~void~
        +upsertAll(entries) Future~void~
        +delete(id) Future~bool~
        +deleteAll() Future~int~
        +markAllRead(readAt) Future~int~
    }
    class InMemoryNotificationInboxStore {
        -Map _entries
    }
    class FileNotificationInboxStore {
        +String path
        -Future _mutations
        -_serialized(action)
        -_read() Future~Map~
        -_write(entries) Future~void~
    }
    NotificationInboxStore <|.. InMemoryNotificationInboxStore
    NotificationInboxStore <|.. FileNotificationInboxStore
    FileNotificationInboxStore ..> InboxNotification : JSON codec
```

The two batch operations, `upsertAll` and `markAllRead`, carry default implementations on the abstract class that simply loop over `upsert`. This is the crucial design lever: a store that can persist a batch in one pass overrides them, and the file store does exactly that, turning what would be *N* full-file rewrites into a single read plus a single write. The doc comments on the base methods state this contract explicitly, and the file store honors it.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L59-L154), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L42-L49)

## Mutation Serialization: The Future-Chain Tail

The file store's first guarantee is that read-modify-write pairs never overlap. Every mutating operation — `upsert`, `upsertAll`, `delete`, `deleteAll`, and `markAllRead` — is wrapped in `_serialized`, which chains the operation onto a persistent `Future<void>` tail named `_mutations`. Each new action runs only after the previous one has settled, so two concurrent ingests cannot both read the same on-disk snapshot and then clobber each other's writes. The tail is kept alive even when an action throws: `_mutations = run.then((_) {}, onError: (_) {})` swallows the error for the *chain* while still propagating it to the *caller* through the returned `run` future. Without that `onError` recovery, a single failed write would poison every subsequent mutation with a rejected-promise cascade.

```mermaid
sequenceDiagram
    participant Caller
    participant Store as FileNotificationInboxStore
    participant Chain as _mutations (tail)
    participant Disk as JSON file

    Caller->>Store: upsert(A)
    Store->>Chain: _mutations.then(() => actionA)
    Note over Chain: actionA = read → mutate → write
    Chain->>Disk: read snapshot
    Chain->>Disk: atomic write (tmp + rename)
    Chain-->>Caller: run completes

    Caller->>Store: upsert(B) (concurrent)
    Store->>Chain: _mutations.then(() => actionB)
    Note over Chain: waits for actionA to settle first
    Chain->>Disk: read snapshot (includes A)
    Chain->>Disk: atomic write
    Chain-->>Caller: run completes
```

The test suite pins this behavior with a stress case that fires twenty `upsert` calls through `Future.wait` and asserts that all twenty entries survive — a direct regression guard against the lost-update race that unserialized read-modify-write would produce.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L169-L178), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L221-L272), [notification_inbox_test.dart](test/notification_inbox_test.dart#L446-L467)

## Atomic JSON Writes: Temp File Plus Rename

The second guarantee is crash-atomic durability. `_write` never mutates the live file in place; it encodes the full entry map to JSON, writes it to a sibling temp path `'$path.tmp'` with `flush: true` so the bytes are forced to disk, and then `rename`s the temp file over the real path. Because a filesystem rename is atomic within a directory, a reader (or a crash) always observes either the complete previous document or the complete new one — never a truncated hybrid. The `flush: true` flag is what makes this *durable* rather than merely atomic: without it, the rename could be reordered ahead of the data flush on some filesystems, leaving a zero-length or stale file after power loss.

```mermaid
flowchart LR
    A[Encode entries to JSON] --> B[Write to path.tmp]
    B --> C{flush to disk}
    C --> D[rename path.tmp to path]
    D --> E[Live file atomically replaced]
    C -. crash before rename .-> F[Original file intact]
    B -. crash before flush .-> F
```

The on-disk envelope is versioned — `{'version': 1, 'entries': [...]}` — so a future schema change can be detected and migrated rather than silently misread. The `entries` array is the source of truth on read, and `_read` rebuilds the id-keyed map from it, keying each entry by its `id` field so that upsert-by-id semantics hold identically in memory and on disk.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L201-L209), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L180-L199)

## Corruption Tolerance and the Un-Serialized Read Path

Reads (`list` and `get`) are intentionally *not* routed through `_serialized` — they call `_read` directly. This is safe precisely because writes are atomic: a read that races a write sees the old or the new complete file, never a partial one, so no lock is needed to protect the read. The design choice trades a small window of staleness (a read may not yet reflect an in-flight write) for the elimination of read-side contention. `_read` is also defensive against a document that is already corrupt — a truncated or hand-edited file makes `jsonDecode` throw a `FormatException`, which `_read` catches and treats as an empty inbox rather than re-throwing. The rationale is operational: if the file is poisoned, `showNow` must still succeed after the OS notification has already posted, so the store degrades to "start over" instead of failing every subsequent operation. A test writes a deliberately truncated `'{"version":1,"entries":[{'` document and asserts that `list()` returns empty and that a fresh `ingest` works again.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L180-L219), [notification_inbox_test.dart](test/notification_inbox_test.dart#L396-L413)

## Batch Operations and the N-Rewrite Avoidance

The distinction between the base contract's default batch behavior and the file store's override is the single most consequential performance decision in this layer. The table below contrasts the two paths; the file store collapses an *N*-entry mutation into one read and one write, which matters both for startup syncs that reconcile many entries and for `markAllRead` flipping an entire backlog.

| Operation | Base default (loops `upsert`) | `FileNotificationInboxStore` override | Disk cost |
|---|---|---|---|
| `upsertAll(entries)` | N reads + N writes | one `_read` + one `_write` | 1 rewrite vs N |
| `markAllRead(readAt)` | N reads + N writes (unread only) | one `_read` + one `_write` | 1 rewrite vs N |
| `deleteAll()` | N deletes | one `_read` + one `_write({})` | 1 rewrite vs N |

Each override still runs inside a single `_serialized` action, so the batch is atomic with respect to other mutations as well as being a single physical write. The engine relies on this: `NotificationInboxService.markAllRead` delegates straight to `store.markAllRead` rather than looping itself, and `reconcile` accumulates all changes into one `toWrite` list and flushes them with a single `store.upsertAll(toWrite)` call. A test confirms that after `markAllRead` flips two entries, reopening the file shows every flip persisted from that one batch write.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L75-L104), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L228-L272), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L105-L114), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L227-L234)

## The Serialization Model

Entry (de)serialization is generated by Zorphy via `json_serializable`, producing `_$InboxNotificationFromJson` and `_$InboxNotificationToJson`. The codec is strict: `$checkedCreate` with `$checkedConvert` guards every field, `importance` is encoded through an enum-name map (`unspecified`/`low`/`default`/`high`), `receivedAt` and `readAt` are epoch-millisecond integers, and `payload` round-trips as a `Map<String, dynamic>`. Nullability is preserved precisely — `subtitle`, `category`, `deeplink`, and `readAt` are emitted only when non-null (`?instance.field` spread), so an unread entry's `readAt` is genuinely absent from the JSON rather than written as `null`.

One subtlety lives outside the generated code: the read-state extension `copyWithReadAt`. The generated `copyWith` skips null arguments by design, so `copyWith(readAt: null)` cannot *clear* a stamp to mark an entry unread. The hand-written extension rebuilds the entry field-by-field to make null-clearing possible, and it short-circuits with `if (readAt == this.readAt) return this` so an unchanged read state produces no new object and, in the file store, no write. This is why read-state transitions are defined once on the entity and shared by the engine, the stores, and any app-supplied store.

Sources: [inbox_notification.g.dart](lib/src/domain/entities/inbox_notification/inbox_notification.g.dart#L9-L48), [inbox_notification.dart](lib/src/domain/entities/inbox_notification/inbox_notification.dart#L13-L33), [inbox_notification_read_state.dart](lib/src/domain/entities/inbox_notification/inbox_notification_read_state.dart#L10-L36)

## Verification Guarantees

The file-backed store is validated against the exact failure modes its design targets, and each test maps to a specific guarantee in the implementation.

| Guarantee | Test scenario | Assertion |
|---|---|---|
| Durability across restart | New service over same file | Deeplinks, payload, and read state survive; unread count correct |
| Corruption recovery | Truncated JSON on disk | `list()` empty, subsequent `ingest` succeeds |
| Single-write batch | `markAllRead` over two entries | Reopened file shows all flips from one write |
| Concurrency safety | 20 parallel `upsert` via `Future.wait` | All 20 entries present, none lost |
| Reconcile persistence | Two services reconcile same file | Second reconcile is a no-op (`isEmpty`), no re-add |

Sources: [notification_inbox_test.dart](test/notification_inbox_test.dart#L358-L468), [notification_inbox_test.dart](test/notification_inbox_test.dart#L870-L894)

## Wiring and Next Steps

The store is injected at the composition root: `registerNotificationDependencies` accepts an optional `inboxStore` and forwards it into `NotificationInboxService`, which falls back to the in-memory default when it is null. This keeps the persistence choice a pure application concern while the engine remains storage-agnostic. For the full registration picture, see [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration); for the reconciliation and badge logic that consumes these stores, continue to [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization); and for the deterministic in-memory adapters used in tests, proceed to [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing).