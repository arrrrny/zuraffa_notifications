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

