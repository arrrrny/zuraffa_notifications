import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

/// v2: notification actions, channels, and the interaction stream —
/// driven through the in-memory v2 adapter.
void main() {
  final context = ZfaContext.root();
  group('channels', () {
    test('registerChannel is idempotent by id; channels lists all', () async {
      final port = InMemoryNotificationAdapterV2();

      await port.registerChannel(
        const NotificationChannel(id: 'alerts', name: 'Alerts'),
        context,
      );
      await port.registerChannel(
        const NotificationChannel(id: 'alerts', name: 'Alerts renamed'),
        context,
      );
      await port.registerChannel(
        const NotificationChannel(
          id: 'quiet',
          name: 'Quiet',
          importance: NotificationImportance.low,
        ),
        context,
      );

      final channels = (await port.channels(context)).valueOrNull!;
      expect(channels, hasLength(2), reason: 'same id re-registers, not adds');
      expect(
        channels.firstWhere((c) => c.id == 'alerts').name,
        'Alerts renamed',
        reason: 'the last registration wins',
      );
      expect(
        channels.firstWhere((c) => c.id == 'quiet').importance,
        NotificationImportance.low,
      );
    });
  });

  group('interaction stream', () {
    test('emitInteraction notifies listeners and records the history', () {
      final port = InMemoryNotificationAdapterV2();
      final seen = <NotificationInteraction>[];
      final unsubscribe = port.onInteraction(seen.add);

      port.emitInteraction(
        const NotificationInteraction(
          notificationId: 'n-1',
          actionId: 'reply',
          timestamp: 1000,
        ),
      );
      port.emitInteraction(
        const NotificationInteraction(
          notificationId: 'n-1',
          actionId: 'default',
          timestamp: 2000,
        ),
      );

      expect(seen, hasLength(2));
      expect(seen.first.actionId, 'reply');
      expect(port.interactions.last.timestamp, 2000);

      unsubscribe();
      port.emitInteraction(
        const NotificationInteraction(
          notificationId: 'n-2',
          actionId: 'dismiss',
          timestamp: 3000,
        ),
      );
      expect(seen, hasLength(2), reason: 'unsubscribed listeners stay quiet');
    });
  });

  group('v2 adapter keeps the v1 surface', () {
    test(
      'immediate/scheduled delivery + permission-gated service still work',
      () async {
        final adapter = InMemoryPermissionAdapter()
          ..setPromptOutcome('notifications', PermissionStatus.granted);
        final port = InMemoryNotificationAdapterV2();
        final service = NotificationService(
          port: port,
          permissions: PermissionService(port: adapter),
        );

        expect(
          (await service.showNow(
            id: 'v2-now',
            title: 't',
            body: 'b',
            context: context,
          )).isOk,
          isTrue,
        );
        expect(
          (await service.showScheduled(
            id: 'v2-later',
            title: 't',
            body: 'b',
            scheduledAt: 9000,
            context: context,
          )).isOk,
          isTrue,
        );

        expect(
          (await service.delivered(context)).valueOrNull!.map((n) => n.id),
          ['v2-now'],
        );
        expect((await service.pending(context)).valueOrNull!.map((n) => n.id), [
          'v2-later',
        ]);
      },
    );
  });

  group('actions on notifications', () {
    test('action equality covers id, title, and opensApp', () {
      const a = NotificationAction(id: 'reply', title: 'Reply');
      const b = NotificationAction(id: 'reply', title: 'Reply');
      const c = NotificationAction(
        id: 'reply',
        title: 'Reply',
        opensApp: false,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });

    test('a tapped action surfaces through the interaction stream with the '
        'notification id', () {
      final port = InMemoryNotificationAdapterV2();
      const actions = [
        NotificationAction(id: 'reply', title: 'Reply'),
        NotificationAction(id: 'archive', title: 'Archive', opensApp: false),
      ];

      NotificationInteraction? tapped;
      port.onInteraction((interaction) => tapped = interaction);

      // Simulate the OS firing the action callback.
      port.emitInteraction(
        NotificationInteraction(
          notificationId: 'message-1',
          actionId: actions.first.id,
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      expect(tapped, isNotNull);
      expect(tapped!.notificationId, 'message-1');
      expect(tapped!.actionId, 'reply');
    });
  });
}
