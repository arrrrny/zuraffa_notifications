import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

/// Issue #3 — the notification inbox revamp: accumulate + preserve
/// deeplinks, read/unread on the profile tab, delete/delete-all,
/// click-to-navigate, the iOS/Android badge count, and the engagement
/// event reported back to Vendure.
void main() {
  final context = ZfaContext.root();
  group('PendingNotification deeplink', () {
    test('carries the deeplink and payload', () {
      const notification = PendingNotification(
        id: 'n1',
        title: 'Order shipped',
        body: 'Track it',
        deeplink: 'raptorr://orders/42',
        payload: {'orderId': 42},
      );

      expect(notification.deeplink, 'raptorr://orders/42');
      expect(notification.payload, {'orderId': 42});
    });
  });

  group('badge count on the port', () {
    test('in-memory adapter records the badge count', () async {
      final port = InMemoryNotificationAdapter();

      await port.setBadgeCount(3, context);
      expect(port.badgeCount, 3);
      await port.setBadgeCount(0, context);
      expect(port.badgeCount, 0);
    });
  });

  group('inbox accumulation', () {
    test(
      'ingest accumulates entries newest-first, preserving deeplinks',
      () async {
        final inbox = NotificationInboxService();

        (await inbox.ingest(
          const PendingNotification(
            id: 'n1',
            title: 'First',
            body: 'b',
            deeplink: 'app://a',
          ),
          receivedAt: 1000,
          context: context,
        )).unwrapped;
        (await inbox.ingest(
          const PendingNotification(
            id: 'n2',
            title: 'Second',
            body: 'b',
            deeplink: 'app://b',
          ),
          receivedAt: 2000,
          context: context,
        )).unwrapped;

        final list = (await inbox.list(context: context)).unwrapped;
        expect(list, hasLength(2), reason: 'notifications accumulate');
        expect(list.first.id, 'n2', reason: 'newest first for the profile tab');
        expect(list.last.id, 'n1');
        expect(
          list.last.deeplink,
          'app://a',
          reason: 'deeplinks are preserved',
        );
        expect(
          (await inbox.unreadCount(context)).unwrapped,
          2,
          reason: 'delivered starts unread',
        );
      },
    );

    test('same id re-ingest replaces content and resets to unread', () async {
      final inbox = NotificationInboxService();

      (await inbox.ingest(
        const PendingNotification(id: 'n1', title: 'Old', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.markRead('n1', context)).unwrapped;
      (await inbox.ingest(
        const PendingNotification(id: 'n1', title: 'New', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;

      final list = (await inbox.list(context: context)).unwrapped;
      expect(list, hasLength(1), reason: 'one entry per notification id');
      expect(list.single.title, 'New');
      expect(list.single.readAt, isNull, reason: 'fresh delivery is unread');
      expect((await inbox.unreadCount(context)).unwrapped, 1);
    });

    test('unreadOnly filter lists only unread entries', () async {
      final inbox = NotificationInboxService();

      (await inbox.ingest(
        const PendingNotification(id: 'a', title: 'A', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.ingest(
        const PendingNotification(id: 'b', title: 'B', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;
      (await inbox.markRead('a', context)).unwrapped;

      final unread = (await inbox.list(
        filter: InboxListFilter.unread,
        context: context,
      )).unwrapped;
      expect(unread, hasLength(1));
      expect(unread.single.id, 'b');
    });
  });

  group('read / unread on the profile tab', () {
    test(
      'markRead stamps readAt, drops unreadCount, and syncs the badge',
      () async {
        final port = InMemoryNotificationAdapter();
        final inbox = NotificationInboxService(port: port);

        (await inbox.ingest(
          const PendingNotification(id: 'n1', title: 't', body: 'b'),
          receivedAt: 1000,
          context: context,
        )).unwrapped;
        (await inbox.ingest(
          const PendingNotification(id: 'n2', title: 't', body: 'b'),
          receivedAt: 2000,
          context: context,
        )).unwrapped;
        expect(port.badgeCount, 2, reason: 'badge tracks the unread count');

        final entry = (await inbox.markRead('n1', context)).unwrapped;
        expect(entry, isNotNull);
        expect(entry!.readAt, isNotNull);
        expect((await inbox.unreadCount(context)).unwrapped, 1);
        expect(port.badgeCount, 1, reason: 'badge follows the read');
      },
    );

    test('markRead of an unknown id returns null', () async {
      final inbox = NotificationInboxService();
      expect((await inbox.markRead('missing', context)).unwrapped, isNull);
    });

    test('markUnread flips an entry back and resyncs the badge', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      (await inbox.ingest(
        const PendingNotification(id: 'n1', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.markRead('n1', context)).unwrapped;
      expect(port.badgeCount, 0);

      (await inbox.markUnread('n1', context)).unwrapped;
      expect((await inbox.unreadCount(context)).unwrapped, 1);
      expect(port.badgeCount, 1);
    });

    test('markAllRead clears every unread and resyncs the badge', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      (await inbox.ingest(
        const PendingNotification(id: 'a', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.ingest(
        const PendingNotification(id: 'b', title: 't', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;

      expect((await inbox.markAllRead(context)).unwrapped, 2);
      expect((await inbox.unreadCount(context)).unwrapped, 0);
      expect(port.badgeCount, 0);
    });
  });

  group('delete / deleteAll', () {
    test('delete removes one entry and resyncs the badge', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      (await inbox.ingest(
        const PendingNotification(id: 'a', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.ingest(
        const PendingNotification(id: 'b', title: 't', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;

      expect((await inbox.delete('a', context)).unwrapped, isTrue);
      expect(
        ((await inbox.list(context: context)).unwrapped).map((e) => e.id),
        ['b'],
      );
      expect(port.badgeCount, 1);
      expect(
        (await inbox.delete('a', context)).unwrapped,
        isFalse,
        reason: 'already gone',
      );
    });

    test('deleteAll clears the inbox and zeroes the badge', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      (await inbox.ingest(
        const PendingNotification(id: 'a', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.ingest(
        const PendingNotification(id: 'b', title: 't', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;

      expect((await inbox.deleteAll(context)).unwrapped, 2);
      expect((await inbox.list(context: context)).unwrapped, isEmpty);
      expect(port.badgeCount, 0);
    });
  });

  group('click to navigate', () {
    test('handleTap returns the preserved deeplink, marks read, and fires '
        'the engagement event', () async {
      final port = InMemoryNotificationAdapter();
      final events = <NotificationEngagementEvent>[];
      final inbox = NotificationInboxService(
        port: port,
        engagement: _RecordingReporter(events),
      );
      (await inbox.ingest(
        const PendingNotification(
          id: 'n1',
          title: 'Order shipped',
          body: 'b',
          deeplink: 'app://orders/42',
          payload: {'orderId': 42},
        ),
        receivedAt: 1000,
        context: context,
      )).unwrapped;

      final deeplink = (await inbox.handleTap(
        const NotificationInteraction(
          notificationId: 'n1',
          actionId: 'default',
          timestamp: 5000,
        ),
        context,
      )).unwrapped;

      expect(deeplink, 'app://orders/42', reason: 'the app navigates here');
      expect(
        (await inbox.unreadCount(context)).unwrapped,
        0,
        reason: 'a tap reads the entry',
      );
      expect(port.badgeCount, 0, reason: 'the OS count follows the click');
      expect(events, hasLength(1));
      expect(events.single.notificationId, 'n1');
      expect(events.single.deeplink, 'app://orders/42');
      expect(events.single.action, NotificationEngagementAction.opened);
      expect(events.single.timestamp, 5000);
    });

    test('handleTap of an unknown notification returns null and reports '
        'nothing', () async {
      final events = <NotificationEngagementEvent>[];
      final inbox = NotificationInboxService(
        engagement: _RecordingReporter(events),
      );

      final deeplink = (await inbox.handleTap(
        const NotificationInteraction(
          notificationId: 'ghost',
          actionId: 'default',
          timestamp: 1,
        ),
        context,
      )).unwrapped;

      expect(deeplink, isNull);
      expect(events, isEmpty);
    });

    test(
      'a non-default actionId still navigates but fires no opened event',
      () async {
        final events = <NotificationEngagementEvent>[];
        final inbox = NotificationInboxService(
          engagement: _RecordingReporter(events),
        );
        (await inbox.ingest(
          const PendingNotification(
            id: 'n1',
            title: 't',
            body: 'b',
            deeplink: 'app://x',
          ),
          receivedAt: 1000,
          context: context,
        )).unwrapped;

        final deeplink = (await inbox.handleTap(
          const NotificationInteraction(
            notificationId: 'n1',
            actionId: 'snooze',
            timestamp: 5000,
          ),
          context,
        )).unwrapped;

        expect(deeplink, 'app://x', reason: 'a deliberate tap navigates');
        expect(
          (await inbox.unreadCount(context)).unwrapped,
          0,
          reason: 'the entry is read',
        );
        expect(
          events,
          isEmpty,
          reason: 'only the default action is an opened engagement',
        );
      },
    );

    test('deeplinkFor looks the link up without touching read state', () async {
      final inbox = NotificationInboxService();
      (await inbox.ingest(
        const PendingNotification(
          id: 'n1',
          title: 't',
          body: 'b',
          deeplink: 'app://x',
        ),
        receivedAt: 1000,
        context: context,
      )).unwrapped;

      expect((await inbox.deeplinkFor('n1', context)).unwrapped, 'app://x');
      expect(
        (await inbox.unreadCount(context)).unwrapped,
        1,
        reason: 'no read side effect',
      );
    });

    test(
      'an engagement reporter failure never breaks the navigation',
      () async {
        final inbox = NotificationInboxService(engagement: _FailingReporter());
        (await inbox.ingest(
          const PendingNotification(
            id: 'n1',
            title: 't',
            body: 'b',
            deeplink: 'app://x',
          ),
          receivedAt: 1000,
          context: context,
        )).unwrapped;

        final deeplink = (await inbox.handleTap(
          const NotificationInteraction(
            notificationId: 'n1',
            actionId: 'default',
            timestamp: 1,
          ),
          context,
        )).unwrapped;

        expect(deeplink, 'app://x');
        expect(inbox.engagementFailures, 1, reason: 'the failure is visible');
      },
    );
  });

  group('file-backed store', () {
    test('entries persist deeplinks and read state across restarts', () async {
      final dir = await Directory.systemTemp.createTemp('issue-3-inbox-');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/inbox.json';

      final first = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      (await first.ingest(
        const PendingNotification(
          id: 'n1',
          title: 'Persisted',
          body: 'b',
          deeplink: 'app://orders/7',
          payload: {'orderId': 7},
        ),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await first.ingest(
        const PendingNotification(id: 'n2', title: 't', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;
      (await first.markRead('n2', context)).unwrapped;

      // A "restart": a brand-new service over the same file.
      final second = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      final list = (await second.list(context: context)).unwrapped;
      expect(list, hasLength(2));
      expect(list.first.id, 'n2');
      expect(list.first.readAt, isNotNull, reason: 'read state survives');
      expect(list.last.deeplink, 'app://orders/7');
      expect(list.last.payload, {'orderId': 7});
      expect((await second.unreadCount(context)).unwrapped, 1);
    });

    test('a corrupt file recovers to empty instead of poisoning ops', () async {
      final dir = await Directory.systemTemp.createTemp('issue-3-inbox-');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/inbox.json';
      // A truncated/hand-edited document: jsonDecode throws on it.
      await File(path).writeAsString('{"version":1,"entries":[{');

      final inbox = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      expect(
        (await inbox.list(context: context)).unwrapped,
        isEmpty,
        reason: 'corrupt = start over',
      );

      (await inbox.ingest(
        const PendingNotification(id: 'fresh', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      expect(
        (await inbox.unreadCount(context)).unwrapped,
        1,
        reason: 'ops work again',
      );
    });

    test('markAllRead flips the whole batch and persists once', () async {
      final dir = await Directory.systemTemp.createTemp('issue-3-inbox-');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/inbox.json';

      final inbox = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      (await inbox.ingest(
        const PendingNotification(id: 'a', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.ingest(
        const PendingNotification(id: 'b', title: 't', body: 'b'),
        receivedAt: 2000,
        context: context,
      )).unwrapped;

      expect((await inbox.markAllRead(context)).unwrapped, 2);
      expect((await inbox.unreadCount(context)).unwrapped, 0);

      // A "restart": one write carried the whole batch.
      final reopened = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      expect(
        ((await reopened.list(
          context: context,
        )).unwrapped).where((e) => e.readAt == null),
        isEmpty,
        reason: 'the single batch write persisted every flip',
      );
    });

    test('concurrent mutations never lose an entry', () async {
      final dir = await Directory.systemTemp.createTemp('issue-3-inbox-');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/inbox.json';

      final store = FileNotificationInboxStore(path);
      await Future.wait([
        for (var i = 0; i < 20; i++)
          store.upsert(
            InboxNotification.fromTrusted(
              id: 'n$i',
              title: 't',
              body: 'b',
              payload: const {},
              importance: NotificationImportance.default_,
              receivedAt: 1000 + i,
            ),
          ),
      ]);

      expect((await store.list()), hasLength(20));
    });

    test(
      'v7 entries with "importance": "default" survive the upgrade',
      () async {
        final dir = await Directory.systemTemp.createTemp('issue-3-inbox-');
        addTearDown(() => dir.delete(recursive: true));
        final path = '${dir.path}/inbox.json';
        // v7's _$NotificationImportanceEnumMap wrote default_ as "default",
        // which the v8 by-name codec cannot decode.
        await File(path).writeAsString(
          jsonEncode({
            'version': 1,
            'entries': [
              <String, Object?>{
                'id': 'legacy',
                'title': 'Legacy',
                'body': 'b',
                'payload': <String, Object?>{},
                'importance': 'default',
                'receivedAt': 1000,
              },
            ],
          }),
        );

        final inbox = NotificationInboxService(
          store: FileNotificationInboxStore(path),
        );
        final entries = (await inbox.list(context: context)).unwrapped;
        expect(entries, hasLength(1), reason: 'the v7 entry decodes');
        expect(entries.single.id, 'legacy');
        expect(entries.single.importance, NotificationImportance.default_);

        // The next write must keep it (the old decode dropped it, then
        // persisted the loss).
        (await inbox.markAllRead(context)).unwrapped;
        final reopened = NotificationInboxService(
          store: FileNotificationInboxStore(path),
        );
        final after = (await reopened.list(context: context)).unwrapped;
        expect(after, hasLength(1), reason: 'the upgrade did not erase it');
        expect(after.single.id, 'legacy');
        expect(after.single.readAt, isNotNull);
      },
    );

    test('an unreadable entry is never erased by a later write', () async {
      final dir = await Directory.systemTemp.createTemp('issue-3-inbox-');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/inbox.json';
      // Written by a newer/older version this codec cannot decode.
      await File(path).writeAsString(
        jsonEncode({
          'version': 1,
          'entries': [
            <String, Object?>{
              'id': 'future',
              'title': 'From another version',
              'body': 'b',
              'payload': <String, Object?>{},
              'importance': 'not-an-importance',
              'receivedAt': 1000,
            },
          ],
        }),
      );

      final store = FileNotificationInboxStore(path);
      expect(await store.list(), isEmpty, reason: 'nothing decodable yet');

      await store.upsert(
        InboxNotification.fromTrusted(
          id: 'fresh',
          title: 't',
          body: 'b',
          payload: const {},
          importance: NotificationImportance.default_,
          receivedAt: 2000,
        ),
      );

      final onDisk =
          jsonDecode(await File(path).readAsString()) as Map<String, Object?>;
      final ids = (onDisk['entries']! as List).cast<Map<String, Object?>>().map(
        (entry) => entry['id'],
      );
      expect(
        ids,
        containsAll(['fresh', 'future']),
        reason: 'the unreadable entry is carried through verbatim',
      );
    });
  });

  group('Vendure engagement reporter', () {
    test('POSTs the engagement event as a GraphQL mutation', () async {
      Uri? capturedUri;
      Map<String, Object?>? capturedBody;
      final client = MockClient((request) async {
        capturedUri = request.url;
        capturedBody = Map<String, Object?>.from(
          jsonDecode(request.body) as Map<String, dynamic>,
        );
        return http.Response(
          '{"data":{"trackNotificationEngagement":{"id":"e1"}}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final reporter = VendureEngagementReporter(
        client: client,
        endpoint: Uri.parse('https://vendure.example.com/shop-api'),
        headers: {'Authorization': 'Bearer t'},
      );

      final sent = await reporter.report(
        const NotificationEngagementEvent(
          notificationId: 'n1',
          deeplink: 'app://orders/42',
          action: NotificationEngagementAction.opened,
          timestamp: 5000,
          payload: {'orderId': 42},
        ),
      );

      expect(sent, isTrue);
      expect(capturedUri, Uri.parse('https://vendure.example.com/shop-api'));
      expect(capturedBody, isNotNull);
      expect(
        capturedBody!['query'],
        contains('trackNotificationEngagement'),
        reason: 'the vendure mutation is sent as GraphQL',
      );
      final variables = capturedBody!['variables'] as Map<String, Object?>;
      final input = variables['input'] as Map<String, Object?>;
      expect(input['notificationId'], 'n1');
      expect(input['deeplink'], 'app://orders/42');
      expect(input['action'], 'opened');
      expect(input['timestamp'], 5000);
    });

    test('a GraphQL errors payload or HTTP failure reports false', () async {
      final failing = VendureEngagementReporter(
        client: MockClient(
          (request) async =>
              http.Response('{"errors":[{"message":"boom"}]}', 200),
        ),
        endpoint: Uri.parse('https://vendure.example.com/shop-api'),
      );
      final httpError = VendureEngagementReporter(
        client: MockClient((request) async => http.Response('nope', 500)),
        endpoint: Uri.parse('https://vendure.example.com/shop-api'),
      );
      const event = NotificationEngagementEvent(
        notificationId: 'n1',
        action: NotificationEngagementAction.opened,
        timestamp: 1,
      );

      expect(await failing.report(event), isFalse);
      expect(await httpError.report(event), isFalse);
    });

    test('the whole 2xx family reports true, not only 200', () async {
      final created = VendureEngagementReporter(
        client: MockClient(
          (request) async => http.Response('{"data":{"id":"e1"}}', 201),
        ),
        endpoint: Uri.parse('https://vendure.example.com/shop-api'),
      );
      final noContent = VendureEngagementReporter(
        client: MockClient((request) async => http.Response('', 204)),
        endpoint: Uri.parse('https://vendure.example.com/shop-api'),
      );
      const event = NotificationEngagementEvent(
        notificationId: 'n1',
        action: NotificationEngagementAction.opened,
        timestamp: 1,
      );

      expect(await created.report(event), isTrue);
      expect(await noContent.report(event), isTrue);
    });
  });

  group('FaultTolerantEngagementReporter', () {
    const event = NotificationEngagementEvent(
      notificationId: 'n1',
      action: NotificationEngagementAction.opened,
      timestamp: 1,
    );

    test('onError fires for a false return, not only for throws', () async {
      final failed = <NotificationEngagementEvent>[];
      final tolerant = FaultTolerantEngagementReporter(_FailingReporter())
        ..onError = (event, error) => failed.add(event);

      expect(await tolerant.report(event), isFalse);
      expect(tolerant.failures, 1);
      expect(failed, [event], reason: 'the common Vendure failure path');
    });

    test('onError fires for a throwing reporter too', () async {
      final failed = <NotificationEngagementEvent>[];
      final tolerant = FaultTolerantEngagementReporter(_ThrowingReporter())
        ..onError = (event, error) => failed.add(event);

      expect(await tolerant.report(event), isFalse);
      expect(tolerant.failures, 1);
      expect(failed, [event]);
    });
  });

  group('NotificationService inbox integration', () {
    test('showNow ingests the delivered notification into the inbox', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final inbox = NotificationInboxService();
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
        inbox: inbox,
      );

      await service.showNow(
        id: 'welcome',
        title: 'Hi',
        body: 'You in?',
        deeplink: 'app://home',
        context: context,
      );

      final list = (await inbox.list(context: context)).unwrapped;
      expect(list, hasLength(1));
      expect(list.single.id, 'welcome');
      expect(list.single.deeplink, 'app://home');
      expect((await inbox.unreadCount(context)).unwrapped, 1);
    });

    test('showScheduled does not ingest at schedule time — the inbox '
        'tracks deliveries, not plans', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);
      final service = NotificationService(
        port: port,
        permissions: PermissionService(port: adapter),
        inbox: inbox,
      );

      final scheduled = await service.showScheduled(
        id: 'reminder',
        title: 'Next week',
        body: 'b',
        scheduledAt: DateTime.now()
            .add(const Duration(days: 7))
            .millisecondsSinceEpoch,
        context: context,
      );

      expect(scheduled.isOk, isTrue);
      expect(
        (await inbox.list(context: context)).unwrapped,
        isEmpty,
        reason: 'not delivered yet',
      );
      expect(port.badgeCount, 0, reason: 'the badge never leads delivery');
      expect((await service.pending(context)).valueOrNull, hasLength(1));
    });

    test('handleTap routes through the inbox', () async {
      final adapter = InMemoryPermissionAdapter()
        ..setPromptOutcome('notifications', PermissionStatus.granted);
      final inbox = NotificationInboxService();
      final service = NotificationService(
        permissions: PermissionService(port: adapter),
        inbox: inbox,
      );
      await service.showNow(
        id: 'n1',
        title: 't',
        body: 'b',
        deeplink: 'app://x',
        context: context,
      );

      final deeplink = (await service.handleTap(
        const NotificationInteraction(
          notificationId: 'n1',
          actionId: 'default',
          timestamp: 10,
        ),
        context,
      )).unwrapped;

      expect(deeplink, 'app://x');
      expect((await inbox.unreadCount(context)).unwrapped, 0);
    });
  });

  // Issue #1207 — a server-backed inbox syncs on every app start, so
  // reconciliation must converge WITHOUT resurrecting read state.
  group('reconcile (authoritative remote sync)', () {
    test('inserts remote entries the inbox has never seen', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      final result = (await inbox.reconcile([
        _remote('n1', receivedAt: 1000, deeplink: 'app://a'),
        _remote('n2', receivedAt: 2000),
      ], context: context)).unwrapped;

      final list = (await inbox.list(context: context)).unwrapped;
      expect(result.added, 2);
      expect(result.addedUnread, 2);
      expect(result.removed, 0);
      expect(result.contentUpdated, 0);
      expect(list.map((e) => e.id), ['n2', 'n1'], reason: 'newest first');
      expect(
        list.firstWhere((e) => e.id == 'n1').deeplink,
        'app://a',
        reason: 'deeplinks survive',
      );
      expect((await inbox.unreadCount(context)).unwrapped, 2);
      expect(port.badgeCount, 2);
    });

    test('never resurrects a locally-read entry as unread', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      (await inbox.ingest(
        const PendingNotification(id: 'n1', title: 't', body: 'b'),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.markRead('n1', context)).unwrapped;
      expect(port.badgeCount, 0);

      // The server still has it unread (read locally, not yet reported).
      final result = (await inbox.reconcile([
        _remote('n1', receivedAt: 1000, readAt: null),
      ], context: context)).unwrapped;

      final entry = ((await inbox.list(context: context)).unwrapped).single;
      expect(entry.readAt, isNotNull, reason: 'a read entry stays read');
      expect((await inbox.unreadCount(context)).unwrapped, 0);
      expect(port.badgeCount, 0, reason: 'the badge must not re-inflate');
      expect(result.markedRead, 0);
      expect(result.added, 0);
    });

    test(
      'marks read when the remote copy is read (read on another device)',
      () async {
        final port = InMemoryNotificationAdapter();
        final inbox = NotificationInboxService(port: port);

        (await inbox.ingest(
          const PendingNotification(id: 'n1', title: 't', body: 'b'),
          receivedAt: 1000,
          context: context,
        )).unwrapped;
        expect((await inbox.unreadCount(context)).unwrapped, 1);

        final result = (await inbox.reconcile([
          _remote('n1', receivedAt: 1000, readAt: 5000),
        ], context: context)).unwrapped;

        final entry = ((await inbox.list(context: context)).unwrapped).single;
        expect(entry.readAt, 5000, reason: 'the remote read state is applied');
        expect(result.markedRead, 1);
        expect((await inbox.unreadCount(context)).unwrapped, 0);
        expect(port.badgeCount, 0);
      },
    );

    test('applies changed remote content but keeps local read state', () async {
      final inbox = NotificationInboxService();

      (await inbox.ingest(
        const PendingNotification(
          id: 'n1',
          title: 'Old title',
          body: 'old body',
          deeplink: 'app://old',
        ),
        receivedAt: 1000,
        context: context,
      )).unwrapped;
      (await inbox.markRead('n1', context)).unwrapped;

      final result = (await inbox.reconcile([
        _remote(
          'n1',
          receivedAt: 1000,
          title: 'New title',
          body: 'new body',
          deeplink: 'app://new',
        ),
      ], context: context)).unwrapped;

      final entry = ((await inbox.list(context: context)).unwrapped).single;
      expect(entry.title, 'New title', reason: 'remote content is canonical');
      expect(entry.body, 'new body');
      expect(entry.deeplink, 'app://new');
      expect(entry.readAt, isNotNull, reason: 'an edit is not a re-delivery');
      expect(result.contentUpdated, 1);
      expect(result.added, 0);
    });

    test(
      'is idempotent — a second identical reconcile changes nothing',
      () async {
        final inbox = NotificationInboxService();
        final remote = [
          _remote('n1', receivedAt: 1000),
          _remote('n2', receivedAt: 2000, readAt: 3000),
        ];

        final first = (await inbox.reconcile(
          remote,
          context: context,
        )).unwrapped;
        final second = (await inbox.reconcile(
          remote,
          context: context,
        )).unwrapped;

        expect(first.added, 2);
        expect(second.added, 0);
        expect(second.contentUpdated, 0);
        expect(second.markedRead, 0);
        expect(second.removed, 0);
        expect(second.isEmpty, isTrue, reason: 'the sync converged');
        expect((await inbox.unreadCount(context)).unwrapped, 1);
      },
    );

    test('never deletes a local-only entry by absence', () async {
      final inbox = NotificationInboxService();

      (await inbox.ingest(
        const PendingNotification(id: 'local-only', title: 't', body: 'b'),
        receivedAt: 500,
        context: context,
      )).unwrapped;

      // The remote page only carries n1 — a paged sync must not nuke the
      // older local history that simply did not fit on this page.
      (await inbox.reconcile([
        _remote('n1', receivedAt: 1000),
      ], context: context)).unwrapped;

      expect(
        ((await inbox.list(context: context)).unwrapped).map((e) => e.id),
        contains('local-only'),
        reason: 'absence from a remote page is not a tombstone',
      );
    });

    test('applies explicit tombstones from removedIds', () async {
      final port = InMemoryNotificationAdapter();
      final inbox = NotificationInboxService(port: port);

      (await inbox.reconcile([
        _remote('n1', receivedAt: 1000),
        _remote('n2', receivedAt: 2000),
      ], context: context)).unwrapped;
      expect(port.badgeCount, 2);

      final result = (await inbox.reconcile(
        const [],
        removedIds: ['n1'],
        context: context,
      )).unwrapped;

      expect(result.removed, 1);
      expect(
        ((await inbox.list(context: context)).unwrapped).map((e) => e.id),
        ['n2'],
      );
      expect(port.badgeCount, 1);
    });

    test('orders by the remote receivedAt, not the local arrival', () async {
      final inbox = NotificationInboxService();

      // Arrives locally now, but the server sent it yesterday.
      (await inbox.ingest(
        const PendingNotification(id: 'old', title: 't', body: 'b'),
        receivedAt: 9_000_000,
        context: context,
      )).unwrapped;

      (await inbox.reconcile([
        _remote('new', receivedAt: 1000),
      ], context: context)).unwrapped;

      expect(
        ((await inbox.list(context: context)).unwrapped).map((e) => e.id),
        ['old', 'new'],
        reason: 'a local-only entry keeps its own arrival time',
      );
    });

    test('adjusts monotonic readAt when both copies are read', () async {
      final inbox = NotificationInboxService();

      (await inbox.reconcile([
        _remote('n1', receivedAt: 1000, readAt: 5000),
      ], context: context)).unwrapped;

      final result = (await inbox.reconcile([
        _remote('n1', receivedAt: 1000, readAt: 3000),
      ], context: context)).unwrapped;

      final entry = ((await inbox.list(context: context)).unwrapped).single;
      expect(
        entry.readAt,
        3000,
        reason: 'earliest read stamp wins monotonically',
      );
      expect(result.readAtAdjusted, 1);
      expect(result.isEmpty, isFalse, reason: 'a stamp adjustment is a write');
    });

    test('survives a restart through the file store', () async {
      final dir = await Directory.systemTemp.createTemp('zn-reconcile');
      final path = '${dir.path}/inbox.json';
      addTearDown(() => dir.delete(recursive: true));

      final first = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      (await first.reconcile([
        _remote('n1', receivedAt: 1000),
        _remote('n2', receivedAt: 2000, readAt: 3000),
      ], context: context)).unwrapped;

      // A brand-new service over the same file = the next app start.
      final second = NotificationInboxService(
        store: FileNotificationInboxStore(path),
      );
      final result = (await second.reconcile([
        _remote('n1', receivedAt: 1000),
        _remote('n2', receivedAt: 2000, readAt: 3000),
      ], context: context)).unwrapped;

      expect(result.isEmpty, isTrue, reason: 'a restart must not re-add');
      expect((await second.unreadCount(context)).unwrapped, 1);
    });
  });
}

InboxNotification _remote(
  String id, {
  int receivedAt = 1000,
  int? readAt,
  String title = 't',
  String body = 'b',
  String? deeplink,
}) => InboxNotification.fromTrusted(
  id: id,
  title: title,
  body: body,
  deeplink: deeplink,
  payload: const {},
  importance: NotificationImportance.default_,
  receivedAt: receivedAt,
  readAt: readAt,
);

class _RecordingReporter implements NotificationEngagementReporter {
  _RecordingReporter(this.events);

  final List<NotificationEngagementEvent> events;

  @override
  Future<bool> report(NotificationEngagementEvent event) async {
    events.add(event);
    return true;
  }
}

class _FailingReporter implements NotificationEngagementReporter {
  @override
  Future<bool> report(NotificationEngagementEvent event) async => false;
}

class _ThrowingReporter implements NotificationEngagementReporter {
  @override
  Future<bool> report(NotificationEngagementEvent event) async {
    throw StateError('network down');
  }
}

extension _UnwrapResult<T> on Result<T, AppFailure> {
  /// The success value, or a thrown error carrying the typed failure.
  T get unwrapped =>
      fold((value) => value, (failure) => throw StateError('$failure'));
}
