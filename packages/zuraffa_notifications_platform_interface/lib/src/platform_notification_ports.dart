import 'package:zuraffa_core/zuraffa_core.dart';

import 'notification_port.dart';

/// The process-wide platform port slot for the real OS adapter.
///
/// A federated platform package registers its adapter here from
/// `registerWith()` (Flutter runs it at app start):
///
/// ```dart
/// platformNotificationPorts.register(MethodChannelNotificationAdapter());
/// ```
///
/// A [ZfaPlatformPortRegistry] (rather than a mutable factory variable)
/// makes the state resettable: `resetForTesting()` disposes the registered
/// port and the next read starts clean.
///
/// The registered platform adapter is cached (one native bridge per
/// process), but the placeholder is stateless: the app-facing package
/// recognises [UnregisteredNotificationPort] and substitutes a fresh
/// in-memory adapter instead of sharing one. A consumer that reads the
/// registry directly before any platform registers gets the no-op
/// placeholder, not a working in-memory port.
final ZfaPlatformPortRegistry<NotificationPort> platformNotificationPorts =
    ZfaPlatformPortRegistry<NotificationPort>(UnregisteredNotificationPort.new);

/// The registry's placeholder for "no platform adapter registered".
///
/// Every operation is a safe no-op (nothing shows, nothing errors) so the
/// package still works as pure Dart before any OS implementation registers.
/// The app-facing package checks for this exact type and swaps in a fresh
/// in-memory adapter (`InMemoryNotificationAdapter`) on every read, because
/// that adapter carries mutable state (pending/delivered entries, the badge
/// count) that must not be shared process-wide.
final class UnregisteredNotificationPort extends NotificationPort {
  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) async => const Ok<void, AppFailure>(null);

  @override
  Future<Result<bool, AppFailure>> cancel(
    String id,
    ZfaContext context,
  ) async => const Ok<bool, AppFailure>(false);

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async =>
      const Ok<void, AppFailure>(null);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) async => const Ok<List<PendingNotification>, AppFailure>([]);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) async => const Ok<List<PendingNotification>, AppFailure>([]);

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) async => const Ok<void, AppFailure>(null);
}
