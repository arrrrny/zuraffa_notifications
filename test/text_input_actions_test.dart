import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

/// Text-input actions (issue #9): a notification action can be a typed
/// quick-reply (placeholder-configurable), and the typed text rides the
/// interaction back to Dart.
void main() {
  final context = ZfaContext.root();

  group('NotificationAction text-input variant', () {
    test('equality covers id, title, opensApp, textInput, placeholder', () {
      const a = NotificationAction(
        id: 'reply',
        title: 'Reply',
        textInput: true,
        placeholder: 'Type a reply',
      );
      const b = NotificationAction(
        id: 'reply',
        title: 'Reply',
        textInput: true,
        placeholder: 'Type a reply',
      );
      const plain = NotificationAction(id: 'reply', title: 'Reply');
      const sameButPlain = NotificationAction(
        id: 'reply',
        title: 'Reply',
        placeholder: 'Type a reply',
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(plain), reason: 'textInput differs');
      expect(a, isNot(sameButPlain), reason: 'placeholder alone differs');
      expect(plain.textInput, isFalse);
      expect(plain.placeholder, isNull);
    });
  });

  group('NotificationInteraction typed reply', () {
    test('carries the typed text; plain taps stay null', () {
      const typed = NotificationInteraction(
        notificationId: 'n-1',
        actionId: 'reply',
        timestamp: 1000,
        text: 'yes, go ahead',
      );
      const plain = NotificationInteraction(
        notificationId: 'n-1',
        actionId: 'default',
        timestamp: 2000,
      );

      expect(typed.text, 'yes, go ahead');
      expect(plain.text, isNull);
    });

    test('a typed reply reaches onInteraction listeners with its text', () {
      final port = InMemoryNotificationAdapterV2();
      final seen = <NotificationInteraction>[];
      port.onInteraction(seen.add);

      port.emitInteraction(
        const NotificationInteraction(
          notificationId: 'n-1',
          actionId: 'reply',
          timestamp: 3000,
          text: 'approve the deploy',
        ),
      );

      expect(seen, hasLength(1));
      expect(seen.single.text, 'approve the deploy');
      expect(seen.single.actionId, 'reply');
    });
  });

  group('actions ride the notification', () {
    test('showNow attaches actions to the delivered notification', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final port = InMemoryNotificationAdapterV2();
      final service = NotificationService(
        port: port,
        permissions: PermissionService(port: adapter),
      );

      final shown = await service.showNow(
        id: 'n-1',
        title: 'Pierre needs you',
        body: 'captcha wall',
        context: context,
        actions: const [
          NotificationAction(id: 'reply', title: 'Reply', textInput: true),
          NotificationAction(id: 'approve', title: 'Approve'),
        ],
      );

      expect(shown.isOk, isTrue);
      final delivered = (await service.delivered(context)).valueOrNull!;
      expect(delivered, hasLength(1));
      expect(delivered.single.actions, hasLength(2));

      final reply = delivered.single.actions.first;
      expect(reply.id, 'reply');
      expect(reply.textInput, isTrue);
      final approve = delivered.single.actions.last;
      expect(approve.id, 'approve');
      expect(approve.textInput, isFalse);
    });

    test('showScheduled attaches actions too; default stays empty', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final port = InMemoryNotificationAdapterV2();
      final service = NotificationService(
        port: port,
        permissions: PermissionService(port: adapter),
      );

      await service.showScheduled(
        id: 'n-2',
        title: 't',
        body: 'b',
        scheduledAt: 90000,
        context: context,
        actions: const [NotificationAction(id: 'skip', title: 'Skip')],
      );
      await service.showNow(id: 'n-3', title: 't', body: 'b', context: context);

      final pending = (await service.pending(context)).valueOrNull!;
      expect(pending.single.actions.single.id, 'skip');

      final delivered = (await service.delivered(context)).valueOrNull!;
      expect(
        delivered.single.actions,
        isEmpty,
        reason: 'no actions passed = empty, never null',
      );
    });
  });
}
