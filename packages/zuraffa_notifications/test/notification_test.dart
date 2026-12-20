import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

/// Spec `001-notification-port` — port contract, in-memory scheduler, and
/// the permission-gated service (pure Dart, real in-memory adapters).
void main() {
  final context = ZfaContext.root();

  // The tap router is a process-wide registry slot; each test starts from a
  // fresh one instead of inheriting the previous test's live stream. (The
  // default port needs no reset: the in-memory fallback is per read.)
  setUp(() async {
    await notificationTapRouters.resetForTesting();
  });

  group('NotificationPort — in-memory adapter', () {
    test('immediate notifications deliver straight away', () async {
      final port = InMemoryNotificationAdapter();

      await port.show(
        const PendingNotification(id: 'n1', title: 'Hi', body: 'There'),
        context,
      );

      expect((await port.delivered(context)).valueOrNull, hasLength(1));
      expect((await port.delivered(context)).valueOrNull!.first.id, 'n1');
      expect(
        (await port.pending(context)).valueOrNull,
        isEmpty,
        reason: 'immediate delivery leaves nothing pending',
      );
    });

    test('scheduled notifications stay pending until due', () async {
      final port = InMemoryNotificationAdapter();

      await port.show(
        const PendingNotification(
          id: 's1',
          title: 'Later',
          body: 'Ping',
          scheduledAt: 5000,
        ),
        context,
      );

      expect((await port.pending(context)).valueOrNull, hasLength(1));
      expect((await port.delivered(context)).valueOrNull, isEmpty);

      // Before the deadline: nothing fires.
      expect(await port.deliverDue(4999), 0);
      expect((await port.delivered(context)).valueOrNull, isEmpty);

      // At/after the deadline: it fires exactly once.
      expect(await port.deliverDue(5000), 1);
      expect((await port.delivered(context)).valueOrNull!.first.id, 's1');
      expect((await port.pending(context)).valueOrNull, isEmpty);
      expect(await port.deliverDue(6000), 0, reason: 'no double delivery');
    });

    test('same id overwrites the pending notification', () async {
      final port = InMemoryNotificationAdapter();

      await port.show(
        const PendingNotification(
          id: 's1',
          title: 'First',
          body: 'b',
          scheduledAt: 5000,
        ),
        context,
      );
      await port.show(
        const PendingNotification(
          id: 's1',
          title: 'Second',
          body: 'b',
          scheduledAt: 9000,
        ),
        context,
      );

      final pending = (await port.pending(context)).valueOrNull!;
      expect(pending, hasLength(1));
      expect(pending.first.title, 'Second');
      expect(pending.first.scheduledAt, 9000);
    });

    test('cancel removes pending; cancelAll clears everything', () async {
      final port = InMemoryNotificationAdapter();
      await port.show(
        const PendingNotification(
          id: 'a',
          title: 'A',
          body: 'b',
          scheduledAt: 100,
        ),
        context,
      );
      await port.show(
        const PendingNotification(
          id: 'b',
          title: 'B',
          body: 'b',
          scheduledAt: 100,
        ),
        context,
      );

      expect((await port.cancel('a', context)).valueOrNull, isTrue);
      expect(
        (await port.cancel('a', context)).valueOrNull,
        isFalse,
        reason: 'already cancelled',
      );
      expect((await port.pending(context)).valueOrNull, hasLength(1));

      await port.cancelAll(context);
      expect((await port.pending(context)).valueOrNull, isEmpty);
    });

    test('the deliverable gate simulates OS-level blocking', () async {
      final port = InMemoryNotificationAdapter()
        ..deliverable = (notification) => notification.id != 'blocked';

      await port.show(
        const PendingNotification(id: 'ok', title: 't', body: 'b'),
        context,
      );
      await port.show(
        const PendingNotification(id: 'blocked', title: 't', body: 'b'),
        context,
      );

      expect((await port.delivered(context)).valueOrNull!.map((n) => n.id), [
        'ok',
      ]);
    });
  });

  group('NotificationService — permission gating', () {
    test('granted permission lets notifications through', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
      );

      final shown = await service.showNow(
        id: 'welcome',
        title: 'Hello',
        body: 'Thanks for signing up',
        context: context,
      );

      expect(shown.isOk, isTrue);
      expect(
        (await service.delivered(context)).valueOrNull!.first.title,
        'Hello',
      );
    });

    test('denied permission blocks delivery without throwing', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.denied);
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
      );

      final shown = await service.showNow(
        id: 'nope',
        title: 't',
        body: 'b',
        context: context,
      );

      expect(shown.errorOrNull, isA<AppFailure>());
      expect((await service.delivered(context)).valueOrNull, isEmpty);
    });

    test(
      'permanently denied returns false (caller routes to settings)',
      () async {
        final adapter = InMemoryPermissionAdapter()
          ..permanentlyDeny('notifications');
        final service = NotificationService(
          permissions: PermissionService(port: adapter),
        );

        expect(
          (await service.showNow(
            id: 'x',
            title: 't',
            body: 'b',
            context: context,
          )).isErr,
          isTrue,
          reason: 'permanently denied must not deliver',
        );
        expect((await service.delivered(context)).valueOrNull, isEmpty);
      },
    );

    test('scheduling rides the same permission gate', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
      );

      final scheduled = await service.showScheduled(
        id: 'remind',
        title: 'Reminder',
        body: 'Stand up',
        scheduledAt: 9000,
        context: context,
      );

      expect(scheduled.isOk, isTrue);
      expect((await service.pending(context)).valueOrNull, hasLength(1));
      expect(
        (await service.pending(context)).valueOrNull!.first.scheduledAt,
        9000,
      );
    });

    test('cancel surfaces through the service', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
      );

      await service.showScheduled(
        id: 'gone',
        title: 't',
        body: 'b',
        scheduledAt: 9000,
        context: context,
      );
      expect((await service.cancel('gone', context)).valueOrNull, isTrue);
      expect((await service.pending(context)).valueOrNull, isEmpty);
    });
  });

  group('NotificationsModule', () {
    test('declares its dependency and wires the stack without GetIt', () async {
      final module = NotificationsModule(
        port: InMemoryNotificationAdapter(),
        permissions: PermissionService(
          port: InMemoryPermissionAdapter()
            ..setPromptOutcome('notifications', PermissionStatus.granted),
        ),
      );

      expect(module.id, 'zuraffa_notifications');
      expect(module.dependsOn, {'zuraffa_permissions'});

      final registry = ZfaTypeRegistry();
      module.registerDescriptors(registry);
      expect(registry.typeNames, isNotEmpty);

      expect((await module.start(context)).isOk, isTrue);
      expect(module.isStarted, isTrue);
      expect(
        (await module.service.showNow(
          id: 'di',
          title: 't',
          body: 'b',
          context: module.context,
        )).isOk,
        isTrue,
      );
      expect(
        (await module.service.delivered(module.context)).valueOrNull,
        hasLength(1),
      );

      await module.stop();
      await module.stop();
      expect(module.isStarted, isFalse);
    });

    test(
      'restart with a new context rebuilds a module-created inbox',
      () async {
        final module = NotificationsModule(
          port: InMemoryNotificationAdapter(),
          permissions: PermissionService(
            port: InMemoryPermissionAdapter()
              ..setPromptOutcome('notifications', PermissionStatus.granted),
          ),
        );
        final contextA = ZfaContext.root(traceId: 'a');
        final contextB = ZfaContext.root(traceId: 'b');

        await module.start(contextA);
        final first = module.inbox;

        await module.stop();
        await module.start(contextB);

        expect(
          identical(module.inbox, first),
          isFalse,
          reason: 'an owned inbox is released on stop and rebuilt on start',
        );
        expect(
          (await module.inbox.syncBadge(contextB)).isOk,
          isTrue,
          reason: 'the rebuilt inbox takes the caller context per call',
        );
        await module.stop();
      },
    );

    test('an injected inbox survives stop/start', () async {
      final injected = NotificationInboxService();
      final module = NotificationsModule(inbox: injected);

      await module.start(ZfaContext.root(traceId: 'a'));
      await module.stop();
      await module.start(ZfaContext.root(traceId: 'b'));

      expect(
        identical(module.inbox, injected),
        isTrue,
        reason: 'constructor injection is configuration, not state',
      );
      await module.stop();
    });
  });

  group('NotificationService — port failures', () {
    test('the port Result is surfaced instead of being swallowed', () async {
      final failure = AppFailure.unexpected(message: 'channel down');
      final service = NotificationService(port: _FailingPort(failure));

      expect((await service.pending(context)).errorOrNull, failure);
      expect((await service.delivered(context)).errorOrNull, failure);
      expect((await service.cancel('x', context)).errorOrNull, failure);
      expect((await service.cancelAll(context)).isOk, isTrue);
    });
  });
}

/// A port whose read/cancel calls fail, for the service's error surface.
class _FailingPort extends NotificationPort {
  final AppFailure failure;

  _FailingPort(this.failure);

  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) async => const Ok<void, AppFailure>(null);

  @override
  Future<Result<bool, AppFailure>> cancel(
    String id,
    ZfaContext context,
  ) async => Err<bool, AppFailure>(failure);

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async =>
      const Ok<void, AppFailure>(null);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) async => Err<List<PendingNotification>, AppFailure>(failure);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) async => Err<List<PendingNotification>, AppFailure>(failure);

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) async => const Ok<void, AppFailure>(null);
}
