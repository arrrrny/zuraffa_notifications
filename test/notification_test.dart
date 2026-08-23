import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart' show GetIt;
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

/// Spec `001-notification-port` — port contract, in-memory scheduler, and
/// the permission-gated service (pure Dart, real in-memory adapters).
void main() {
  group('NotificationPort — in-memory adapter', () {
    test('immediate notifications deliver straight away', () async {
      final port = InMemoryNotificationAdapter();

      await port.show(
        const PendingNotification(id: 'n1', title: 'Hi', body: 'There'),
      );

      expect(await port.delivered(), hasLength(1));
      expect((await port.delivered()).first.id, 'n1');
      expect(
        await port.pending(),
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
      );

      expect(await port.pending(), hasLength(1));
      expect(await port.delivered(), isEmpty);

      // Before the deadline: nothing fires.
      expect(await port.deliverDue(4999), 0);
      expect(await port.delivered(), isEmpty);

      // At/after the deadline: it fires exactly once.
      expect(await port.deliverDue(5000), 1);
      expect((await port.delivered()).first.id, 's1');
      expect(await port.pending(), isEmpty);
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
      );
      await port.show(
        const PendingNotification(
          id: 's1',
          title: 'Second',
          body: 'b',
          scheduledAt: 9000,
        ),
      );

      final pending = await port.pending();
      expect(pending, hasLength(1));
      expect(pending.first.title, 'Second');
      expect(pending.first.scheduledAt, 9000);
    });

    test('cancel removes pending; cancelAll clears everything', () async {
      final port = InMemoryNotificationAdapter()
        ..show(
          const PendingNotification(
            id: 'a',
            title: 'A',
            body: 'b',
            scheduledAt: 100,
          ),
        )
        ..show(
          const PendingNotification(
            id: 'b',
            title: 'B',
            body: 'b',
            scheduledAt: 100,
          ),
        );

      expect(await port.cancel('a'), isTrue);
      expect(await port.cancel('a'), isFalse, reason: 'already cancelled');
      expect(await port.pending(), hasLength(1));

      await port.cancelAll();
      expect(await port.pending(), isEmpty);
    });

    test('the deliverable gate simulates OS-level blocking', () async {
      final port = InMemoryNotificationAdapter()
        ..deliverable = (notification) => notification.id != 'blocked';

      await port.show(
        const PendingNotification(id: 'ok', title: 't', body: 'b'),
      );
      await port.show(
        const PendingNotification(id: 'blocked', title: 't', body: 'b'),
      );

      expect((await port.delivered()).map((n) => n.id), ['ok']);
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
      );

      expect(shown, isTrue);
      expect((await service.delivered()).first.title, 'Hello');
    });

    test('denied permission blocks delivery without throwing', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.denied);
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
      );

      final shown = await service.showNow(id: 'nope', title: 't', body: 'b');

      expect(shown, isFalse);
      expect(await service.delivered(), isEmpty);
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
          await service.showNow(id: 'x', title: 't', body: 'b'),
          isFalse,
          reason: 'permanently denied must not deliver',
        );
        expect(await service.delivered(), isEmpty);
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
      );

      expect(scheduled, isTrue);
      expect(await service.pending(), hasLength(1));
      expect((await service.pending()).first.scheduledAt, 9000);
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
      );
      expect(await service.cancel('gone'), isTrue);
      expect(await service.pending(), isEmpty);
    });
  });

  group('registerNotificationDependencies', () {
    test('wires port + service onto GetIt with an injected permission '
        'service', () async {
      final getIt = GetIt.asNewInstance();
      final permissions = PermissionService(
        port: InMemoryPermissionAdapter()
          ..setPromptOutcome('notifications', PermissionStatus.granted),
      );
      registerNotificationDependencies(getIt, permissions: permissions);

      final service = getIt<NotificationService>();
      expect(await service.showNow(id: 'di', title: 't', body: 'b'), isTrue);
      expect(await service.delivered(), hasLength(1));
    });
  });
}
