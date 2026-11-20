## 7.6.1 - 2026-11-20

- Fleet alignment to 7.6.1 and pub.dev 160/160 pana compliance.

# Changelog

## 7.3.8 - 2026-11-07

- `listenForTaps()` no longer initializes the Flutter binding: calling `WidgetsFlutterBinding.ensureInitialized()` during Dart plugin registration (which runs before the app's `main()`) crashed every host app at startup with `LateInitializationError: _initialLifecycleState has not been initialized` (black screen). The binding must be initialized by the app first; `listenForTaps` now only installs the method handler and documents the ordering contract.
- Bump `zuraffa_notifications` to ^7.3.8.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: the whole zuraffa family ships at one version; the outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService).

## 7.3.0 - 2026-10-30

- Notification inbox revamp: typed local notifications with a profile-tab inbox (accumulate + deeplinks, read/unread, delete/delete-all, badge counts, Vendure engagement reporting), the platform interface + federated adapters, and the DI composition root — published as the first member release of this package.
