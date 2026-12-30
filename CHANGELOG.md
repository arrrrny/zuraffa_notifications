## 8.0.0-dev.72 - 2026-12-30

Release 8.0.0-dev.72: core/codegen 8.0.0-dev.72, zorphy 3.11.8, zuraffa_ci 1.5.13, mutation_test 2.0.11, mutation_gate 0.20.2

## 8.0.0-dev.70 - 2026-12-28

Mono-version alignment to 8.0.0-dev.70 (zuraffa_core ^8.0.0-dev.70, zorphy 3.11.7, zuraffa_ci 1.5.12, mutation_gate 0.20.1, mutation_test 2.0.9).

## 8.0.0-dev.66 - 2026-12-25

8.0.0-dev.66 train line (core/codegen/zuraffa/flutter dev.66), zorphy 3.11.4, mutation_gate 0.19.0, mutation_test 2.0.7, zuraffa_ci 1.5.8.

## 8.0.0-dev.63 - 2026-12-23

dev.63 release: zorphy 3.11.2, zuraffa_ci 1.5.7, mutation_test 2.0.5, mutation_gate 0.18.7

## 8.0.0-dev.61 - 2026-12-23

dev.61 release: zorphy 3.11.1, zuraffa_ci 1.5.5, mutation_test 2.0.4, mutation_gate 0.18.6

## 8.0.0-dev.60 - 2026-12-22

dev.60 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.58 - 2026-12-21

### Changed
- Mono-version alignment to 8.0.0-dev.58: fleet deps and the mutation toolchain floors move together.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.45 - 2026-12-17

Zuraffa 8.0.0-dev.45: zorphy ^3.9.5, zuraffa_core ^8.0.0-dev.45

## Unreleased

- **Endorsed federated plugin.** The app-facing package now declares `flutter.plugin.platforms.{android,ios,macos}.default_package` and depends on the three OS packages, so an app that depends on `zuraffa_notifications` alone resolves the right native implementation for its platform (previously the OS packages had to be wired explicitly). The shared contract (`NotificationPort` family, `PendingNotification`, `NotificationAction`, `NotificationImportance`, `NotificationInteraction`, `NotificationTapRouter`, `platformNotificationPorts`) moved to `zuraffa_notifications_platform_interface`, re-exported unchanged from `zuraffa_notifications`: the platform interface no longer depends on the app-facing package, which is what made the endorsed declaration a dependency cycle. The OS packages now depend only on the platform interface.
- **Android/iOS `registerWith()` now binds the real platform adapter.** They set `ZuraffaNotificationsPlatform.instance` and register `MethodChannelNotificationAdapter` in `platformNotificationPorts` (previously they only called `listenForTaps()`, which throws before the Flutter binding exists, so both platforms silently stayed on `InMemoryNotificationAdapter`). `listenForTaps()` is the app's call, after `WidgetsFlutterBinding.ensureInitialized()`.
- **The tap stream is a managed resource.** `NotificationTapRouter` replaces the static, never-closed `StreamController.broadcast()`; it lives in `notificationTapRouters` (`ZfaPlatformPortRegistry`) and `NotificationsModule.stop()` closes it. The error-swallowing `catchError` is gone: `listenForTaps()` awaits `tapsReady` and handles only `MissingPluginException` (no native side).
- **`NotificationService` takes a per-call `ZfaContext` and returns `Result<T, AppFailure>`.** The stored context field, the `bool`/`List` wrappers and the mutable `lastPortFailure` are removed; `ensurePermission`, `showNow`, `showScheduled`, `cancel`, `cancelAll`, `pending` and `delivered` all keep the typed result. A denied permission is `Err(PolicyDeniedFailure)`.
- **`setPlatformNotificationPortFactory` is replaced by `platformNotificationPorts`** (`ZfaPlatformPortRegistry<NotificationPort>`), so platform state is resettable instead of an unresettable global. `NotificationPort` is a `ZfaPlatformPort`. The registry's unregistered placeholder (`UnregisteredNotificationPort`) is a stateless no-op: a direct read of `platformNotificationPorts.port` before a platform registers gets no-op delivery, and `defaultNotificationPort()` is the entry point that substitutes a fresh `InMemoryNotificationAdapter` instead (it previously subclassed the in-memory adapter, which shared its mutable state process-wide).
- **Federated workspace layout.** The sub-packages moved under `packages/` and share one Dart workspace resolution; `zuraffa_permissions` resolves from pub.dev again (the private `pub.zuzu.dev` hosted pin is gone), and `lints` is included in the root `analysis_options.yaml`.
- **Release gates.** Added `api.txt` (checked with `api_summary --check`), the `zuraffa_mutation_gate` scope (`mutation-scope.xml` + `scripts/mutation_gate.sh`) and hardened PR CI (`.github/workflows/test.yml`: format, analyze `--fatal-infos`, tests per member, example, native Android/iOS/macOS builds; `mutation.yml` for the sharded mutation sweep).

## 8.0.0-dev.37 - 2026-12-13

- Migrated the federated family onto the Zuraffa v8 kernel (`zuraffa_core ^8.0.0-dev.37`) and Zorphy 3.8.2.
- `get_it`, `package:zuraffa` and the generated `lib/src/di/` tree are gone; `NotificationsModule implements ZfaModule` (`dependsOn: {'zuraffa_permissions'}`) exposes the port, permission service, inbox and service as constructor-injected getters.
- `NotificationPort` (and its v2 extension) methods take a trailing `ZfaContext` and return `Result<T, AppFailure>`; platform adapters map native errors to typed failures at the boundary.
- Entities use Zorphy v3 archetypes with `.zorphy.dart` parts only; every `.g.dart` part/file and json_serializable are removed.

## 7.6.2 - 2026-11-20

- **New `NotificationInboxService.reconcile(remote, {removedIds})`** — converges the inbox against an authoritative remote list, for server-backed inboxes that sync on every app start. `ingest` means "a notification just arrived here" (a re-delivery resets to unread, correctly); `reconcile` means "the remote list describes what exists", so it inserts unknown ids, applies changed remote content, and merges read state **monotonically** — an entry is read when *either* copy is read. A locally-read entry is therefore never resurrected as unread by a stale remote copy, which is what previously re-inflated the OS badge on every launch. Absence from a remote *page* is never treated as a deletion (safe for paginated syncs); deletions are explicit via `removedIds` tombstones.
- Returns the new `InboxReconciliation` value (`added`, `addedUnread`, `contentUpdated`, `markedRead`, `readAtAdjusted`, `removed`, `isEmpty`, `hasNewUnread`) so a caller can decide whether to surface an app-start banner without re-diffing the inbox.
- **New `NotificationInboxStore.upsertAll(entries)`** — batch write with a default per-entry loop, overridden by `FileNotificationInboxStore` to persist the whole batch in one read + one write (mirroring `markAllRead`), so syncing N entries costs one file rewrite instead of N.
- **New `InboxNotificationReadState` extension (`copyWithReadAt`, `markedReadAt`)** — shared read-state transition on `InboxNotification` that reconstructs the entry field-by-field (since Zorphy `copyWith` skips null arguments), shared by `NotificationInboxService`, `NotificationInboxStore`, and consumer stores.

## 7.6.1 - 2026-11-20

7.6.1: pub.dev score improvements across the fleet — added a pana-recognized example/README.md to 12 packages (zuraffa_observability, session, storage, graphql, minio, tui, ffi, vendure, flutter, inappwebview, ocr, purchase); cleared all analyzer infos in zuraffa and zuraffa_flutter (deprecated flutter/material.dart -> material_ui, withOpacity -> withValues) for 50/50 static analysis.

## 7.6.0 - 2026-11-19

Fleet release 7.6.0: zuraffa_observability moves its OTel base to dartastic_opentelemetry with a sealed test-capture seam + facade re-exports (issue #4); zuraffa_vendure + zuraffa_graphql adopt graphql_plus ^5.3.0; fleet-wide zorphy/zorphy_annotation raised to ^2.5.1 with all entities regenerated from scratch.

## 7.5.0 - 2026-11-15

Release 7.5.0: Signal-backed view-state migration template with SignalScope ownership (#2076); signal listener/subscription cleanup on eager-delivery throw (#2081, #2083); UseCase/StreamUseCase catch-all SEVERE logs now carry the cause (#2077, #2079); dependencies upgraded and pinned to latest resolvable.

## 7.4.2 - 2026-11-13

- Mono-version fleet alignment to 7.4.2; internal dependencies refreshed; xml override 7.1.0.

## 7.4.1 - 2026-11-11

Fleet release 7.4.1: core adds zfa tunnel (Cloudflare-hosted MCP servers), MCP streamable-HTTP transport with usecase tools, blocking lifecycle hooks (#2032), typed tool param coercion (#2061); whole fleet mono-aligned to 7.4.1.

## 7.4.0 - 2026-11-08

- Text-input notification actions (#9): `NotificationAction` gains `textInput` + `placeholder` and moves to the domain layer (`domain/entities/notification_action/`); `PendingNotification`, `showNow` and `showScheduled` accept `actions`; the typed text rides the tap stream as `NotificationInteraction.text`.
- Platform interface 7.4.0: new `NotificationWireCodec` owns the MethodChannel payload both ways (`actions` on `showNotification`, `text` on `onNotificationTap`); the method-channel classes are thin delegates over it, so the wire contract is verifiable in pure Dart. Protocol docs updated; `actions_wire_test` + `wire_codec_test` exercise the real adapter (flutter_test on CI; the codec verified 38/38 in-sandbox via a relative-import kernel driver).
- Native: iOS/macOS register `UNTextInputNotificationAction` categories — a per-notification category when the caller gives none, with a registry that preserves coexisting categories (`setNotificationCategories` replaces the whole set) — and forward `userText` on the tap; Android adds action buttons via PendingIntents (distinct request codes from the same counter as notification ids) with RemoteInput quick replies read back in `extractTap` (v1 degradation: every action opens the app on Android; `opensApp: false` is honored on iOS/macOS, the Android background-receiver path is deferred).
- Mono-version fleet alignment to 7.4.0.

## 7.3.8 - 2026-11-07

- `NotificationService` now defaults to a platform `NotificationPort` via `setPlatformNotificationPortFactory`, the same pattern `PermissionService` uses: a federated platform package calls it from `registerWith()` and any app gets the real OS adapter without wiring one by hand. Until then the package stays pure Dart and defaults to `InMemoryNotificationAdapter` (tests, custom ports).
- Bump `zuraffa_permissions` to ^7.3.8 (the factory fix the permission gate needs).

## 7.3.7 - 2026-11-07

- Mono-version fleet alignment to 7.3.7; internal dependencies refreshed; xml override 7.1.0.

## 7.3.6 - 2026-11-02

- Mono-version fleet alignment to 7.3.6; internal dependencies refreshed; xml override 7.1.0.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## 7.3.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family ships at 7.3.0 together with the core.
- `zuraffa` dependency constraints unified to ^7.3.0; cross-family constraints move with the release.
- Fleet-wide `dependency_overrides: xml: 7.1.0`; README install guides refreshed to 7.3.0.

## 7.2.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family now ships at the same version as the core.
- `zuraffa` dependency constraint unified to ^7.2.0 across the fleet.
- zuraffa_storage now wraps the maintained `zuraffa_minio` fork instead of the abandoned `minio` package (xml 7 compatible).
- Fleet-wide `dependency_overrides: xml: 7.1.0` policy; README install guides refreshed to the release version.

# Changelog

