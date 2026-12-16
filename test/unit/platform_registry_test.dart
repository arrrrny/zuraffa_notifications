import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

/// The platform-port and tap-router registries: resettable state (no leak
/// across tests or profiles) and a tap stream whose lifecycle
/// `NotificationsModule.stop()` owns.
void main() {
  setUp(() async {
    await platformNotificationPorts.resetForTesting();
    await notificationTapRouters.resetForTesting();
  });

  tearDown(() async {
    await platformNotificationPorts.resetForTesting();
    await notificationTapRouters.resetForTesting();
  });

  group('platformNotificationPorts', () {
    test('defaults to a fresh in-memory adapter per read', () {
      final first = defaultNotificationPort();

      expect(first, isA<InMemoryNotificationAdapter>());
      expect(
        identical(defaultNotificationPort(), first),
        isFalse,
        reason: 'the stateful in-memory fallback is never shared',
      );
    });

    test('a registered platform adapter wins over the default', () {
      final adapter = InMemoryNotificationAdapter();
      platformNotificationPorts.register(adapter);

      expect(identical(defaultNotificationPort(), adapter), isTrue);
    });

    test('resetForTesting disposes the registered port', () async {
      final adapter = _DisposeProbe();
      platformNotificationPorts.register(adapter);

      await platformNotificationPorts.resetForTesting();

      expect(adapter.disposed, isTrue);
      expect(identical(defaultNotificationPort(), adapter), isFalse);
    });

    test('dispose closes a registry for good', () async {
      final registry = ZfaPlatformPortRegistry<NotificationPort>(
        InMemoryNotificationAdapter.new,
      );
      await registry.dispose();

      expect(() => registry.port, throwsStateError);
    });
  });

  group('notificationTapRouters', () {
    test('taps reach the subscribers of the current router', () async {
      final seen = <NotificationInteraction>[];
      final sub = notificationTapRouter.taps.listen(seen.add);
      addTearDown(sub.cancel);

      notificationTapRouter.add(
        const NotificationInteraction(
          notificationId: 'n1',
          actionId: 'default',
          timestamp: 1,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(seen, hasLength(1));
      expect(seen.single.notificationId, 'n1');
    });

    test('NotificationsModule.stop() closes the tap stream', () async {
      final module = NotificationsModule();
      await module.start(ZfaContext.root());
      final router = notificationTapRouter;
      final done = expectLater(router.taps, emitsDone);

      await module.stop();

      expect(router.isClosed, isTrue);
      expect(NotificationTapRouter.liveCount, 0);
      await done;
    });

    test('a start after stop reads a fresh router', () async {
      final module = NotificationsModule();
      await module.start(ZfaContext.root());
      final first = notificationTapRouter;

      await module.stop();
      await module.start(ZfaContext.root());
      final second = notificationTapRouter;

      expect(identical(first, second), isFalse);
      expect(second.isClosed, isFalse);
      await module.stop();
    });

    test(
      'stopping one module keeps another started module\'s stream live',
      () async {
        final first = NotificationsModule();
        final second = NotificationsModule();
        await first.start(ZfaContext.root());
        await second.start(ZfaContext.root());
        final shared = notificationTapRouter;

        await first.stop();

        expect(shared.isClosed, isFalse);
        expect(identical(notificationTapRouter, shared), isTrue);

        await second.stop();

        expect(shared.isClosed, isTrue);
      },
    );

    test('stop is idempotent for the tap stream', () async {
      final module = NotificationsModule();
      await module.start(ZfaContext.root());

      await module.stop();
      await module.stop();

      expect(NotificationTapRouter.liveCount, 0);
    });
  });

  group('NotificationService per-call context', () {
    test('a cancelled context answers Err instead of throwing', () async {
      final service = NotificationService(
        permissions: PermissionService(port: InMemoryPermissionAdapter()),
      );
      final cancelled = ZfaContext.root(
        cancellation: CancellationToken()..cancel('unit'),
      );

      final result = await service.cancel('missing', cancelled);

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('the context is per call, not stored on the service', () async {
      final service = NotificationService(
        permissions: PermissionService(port: InMemoryPermissionAdapter()),
      );
      final cancelled = ZfaContext.root(
        cancellation: CancellationToken()..cancel('unit'),
      );

      final blocked = await service.pending(cancelled);
      final live = await service.pending(ZfaContext.root());

      expect(blocked.isErr, isTrue);
      expect(live.isOk, isTrue, reason: 'the live call has a live context');
    });
  });
}

/// A port that records its dispose, for the registry lifecycle test.
class _DisposeProbe extends InMemoryNotificationAdapter {
  bool disposed = false;

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}
