// Headless deterministic verification suite for zuraffa_notifications.
// Exercises REQ-01, REQ-02 (re-export parity), and REQ-06..REQ-10 offline.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart'
    as contract;
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';
// WORKAROUND(entity-query-barrel-collision): https://github.com/arrrrny/zuraffa_core/issues/598 — .workarounds/entity-query-barrel-collision/workaround.md
import 'package:zuraffa_permissions/zuraffa_permissions.dart' hide EntityQuery;

import 'package:zuraffa_notifications_package_example/main.dart';

class _InMemoryNotificationRequestRepository
    implements NotificationRequestRepository {
  final Map<String, NotificationRequest> _items =
      <String, NotificationRequest>{};

  @override
  Future<Result<NotificationRequest, AppFailure>> create(
    NotificationRequest notificationRequest,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    _items[notificationRequest.id] = notificationRequest;
    return Ok<NotificationRequest, AppFailure>(notificationRequest);
  }

  @override
  Future<Result<NotificationRequest, AppFailure>> get(
    EntityQuery query,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    final id = query.params['id'];
    final item = id is String ? _items[id] : null;
    if (item == null) {
      return Err<NotificationRequest, AppFailure>(
        AppFailure.notFound(
          message: 'NotificationRequest $id not found',
          code: 'not_found',
        ),
      );
    }
    return Ok<NotificationRequest, AppFailure>(item);
  }

  @override
  Future<Result<List<NotificationRequest>, AppFailure>> getList(
    EntityQuery query,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    Iterable<NotificationRequest> values = _items.values;
    final category = query.params['category'];
    if (category != null) {
      values = values.where((item) => item.category == category);
    }
    var list = values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final offset = query.offset ?? 0;
    if (offset > 0) {
      list = list.skip(offset).toList();
    }
    final limit = query.limit;
    if (limit != null) {
      list = list.take(limit).toList();
    }
    return Ok<List<NotificationRequest>, AppFailure>(list);
  }

  @override
  Future<Result<void, AppFailure>> delete(
    EntityQuery query,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    final id = query.params['id'];
    if (id is! String || _items.remove(id) == null) {
      return Err<void, AppFailure>(
        AppFailure.notFound(
          message: 'NotificationRequest $id not found',
          code: 'not_found',
        ),
      );
    }
    return const Ok<void, AppFailure>(null);
  }
}

class _ThrowingEngagementReporter implements NotificationEngagementReporter {
  @override
  Future<bool> report(NotificationEngagementEvent event) async {
    throw StateError('Simulated engagement outage');
  }
}

class _RealLoopbackHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final context = ZfaContext.root();

  setUp(() async {
    await platformNotificationPorts.resetForTesting();
    await notificationTapRouters.resetForTesting();
    notificationMessenger = const UnavailableNotificationMessenger();
  });

  tearDown(() async {
    await platformNotificationPorts.resetForTesting();
    await notificationTapRouters.resetForTesting();
    notificationMessenger = const UnavailableNotificationMessenger();
  });

  testWidgets('REQ-01: local path bootstrap, messenger wiring & example widget', (
    tester,
  ) async {
    // Before installation, default messenger is unavailable.
    expect(notificationMessenger, isA<UnavailableNotificationMessenger>());
    installNotificationMessenger();
    expect(
      notificationMessenger,
      isNot(isA<UnavailableNotificationMessenger>()),
    );

    // Before registration, defaultNotificationPort returns fresh in-memory adapter.
    final firstFallback = defaultNotificationPort();
    final secondFallback = defaultNotificationPort();
    expect(firstFallback, isA<InMemoryNotificationAdapter>());
    expect(identical(firstFallback, secondFallback), isFalse);

    // After registration, defaultNotificationPort returns the registered port.
    final customPort = InMemoryNotificationAdapter();
    platformNotificationPorts.register(customPort);
    expect(identical(defaultNotificationPort(), customPort), isTrue);

    // Verify the interactive app renders and sends an offline notification.
    final permissionAdapter = InMemoryPermissionAdapter()
      ..setPromptOutcome('notifications', PermissionStatus.granted);
    await tester.pumpWidget(
      NotificationsExampleApp(
        permissionAdapter: permissionAdapter,
        port: customPort,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Zuraffa Notifications'), findsOneWidget);
    expect(find.text('Send Now'), findsOneWidget);
    await tester.tap(find.text('Send Now'));
    await tester.pumpAndSettle();
    expect(find.text('Order update #1'), findsOneWidget);

    // Confirm re-export identity between contract barrel and app-facing barrel.
    expect(
      identical(notificationTapRouters, contract.notificationTapRouters),
      isTrue,
    );
    expect(
      identical(platformNotificationPorts, contract.platformNotificationPorts),
      isTrue,
    );
    // ignore: avoid_print -- Example verification runner contract.
    print(
      '[PASS] REQ-01: Pub.dev placement, path bootstrap & messenger wiring',
    );
  });

  test('REQ-06: Zorphy v3 entities, companions & read-state helper', () {
    // InboxNotification wire round-trip, patch, mock data, fields & lenses.
    final inbox = InboxNotification.fromTrusted(
      id: 'inbox-1',
      title: 'Welcome',
      body: 'Hello from Zorphy',
      subtitle: 'Intro',
      category: 'general',
      deeplink: 'app://welcome',
      payload: const <String, Object?>{'welcome': true},
      importance: NotificationImportance.high,
      receivedAt: 1000,
      readAt: 2000,
    );
    final inboxWire = InboxNotification.fromWire(inbox.toWire());
    expect(inboxWire.isOk, isTrue);
    expect(inboxWire.valueOrNull, equals(inbox));

    final inboxJson = InboxNotification.fromJson(inbox.toJson());
    expect(inboxJson.valueOrNull, equals(inbox));

    final inboxPatch = InboxNotificationPatch().withTitle('Updated title');
    final patchedInbox = inboxPatch.apply(inbox);
    expect(patchedInbox.title, 'Updated title');
    expect(patchedInbox.body, inbox.body);
    expect(patchedInbox.readAt, 2000);

    // copyWithReadAt(null) and copyWith(readAt: null) both clear readAt.
    final cleared = inbox.copyWithReadAt(null);
    expect(cleared.readAt, isNull);
    final marked = cleared.markedReadAt(3000);
    expect(marked.readAt, 3000);
    expect(marked.markedReadAt(4000).readAt, 3000);

    expect(InboxNotificationFields.all, isNotEmpty);
    expect(InboxNotification.lenses.title.get(inbox), 'Welcome');
    expect(InboxNotificationMockData.list(count: 2), hasLength(2));
    expect(InboxNotificationWireFixtures.validMap(), isNotEmpty);
    expect(InboxNotificationWireFixtures.corruptMaps(), isNotEmpty);

    // NotificationRequest round-trip, patch, mock data, lenses & fields.
    final request = NotificationRequestMockData.single(seed: 1);
    expect(
      NotificationRequest.fromWire(request.toWire()).valueOrNull,
      equals(request),
    );
    expect(
      NotificationRequestPatch().withTitle('Req v2').apply(request).title,
      'Req v2',
    );
    expect(NotificationRequestFields.all, isNotEmpty);
    expect(NotificationRequest.lenses.id.get(request), request.id);
    expect(NotificationRequestWireFixtures.validMap(), isNotEmpty);

    // ScheduledNotification round-trip, patch, mock data, lenses & fields.
    final scheduled = ScheduledNotificationMockData.single(seed: 2);
    expect(
      ScheduledNotification.fromWire(scheduled.toWire()).valueOrNull,
      equals(scheduled),
    );
    expect(
      ScheduledNotificationPatch()
          .withDeliveredAt(9999)
          .apply(scheduled)
          .deliveredAt,
      9999,
    );
    expect(ScheduledNotificationFields.all, isNotEmpty);
    expect(ScheduledNotification.lenses.id.get(scheduled), scheduled.id);
    expect(ScheduledNotificationWireFixtures.validMap(), isNotEmpty);

    // ignore: avoid_print -- Example verification runner contract.
    print('[PASS] REQ-06: Zorphy v3 domain entities, companions & read state');
  });

  test(
    'REQ-07: NotificationRequest repository, EntityQuery & CRUD use cases',
    () async {
      final repository = _InMemoryNotificationRequestRepository();
      final create = CreateNotificationRequestUseCase(repository);
      final get = GetNotificationRequestUseCase(repository);
      final getList = GetNotificationRequestListUseCase(repository);
      final delete = DeleteNotificationRequestUseCase(repository);

      final req1 = NotificationRequest.fromTrusted(
        id: 'r-1',
        title: 'Promo',
        body: 'Save 10%',
        category: 'marketing',
        importance: NotificationImportance.low,
      );
      final req2 = NotificationRequest.fromTrusted(
        id: 'r-2',
        title: 'Alert',
        body: 'Shipped',
        category: 'orders',
        importance: NotificationImportance.high,
      );

      expect((await create.execute(req1, context)).isOk, isTrue);
      expect((await create.execute(req2, context)).isOk, isTrue);
      expect(
        (await get.execute(
          const EntityQuery(params: <String, Object?>{'id': 'r-1'}),
          context,
        )).valueOrNull,
        equals(req1),
      );

      final ordersOnly = await getList.execute(
        const EntityQuery(
          params: <String, Object?>{'category': 'orders'},
          limit: 1,
        ),
        context,
      );
      expect(ordersOnly.valueOrNull, equals(<NotificationRequest>[req2]));

      expect(
        (await delete.execute(
          const EntityQuery(params: <String, Object?>{'id': 'r-1'}),
          context,
        )).isOk,
        isTrue,
      );
      expect(
        (await get.execute(
          const EntityQuery(params: <String, Object?>{'id': 'r-1'}),
          context,
        )).isErr,
        isTrue,
      );
      expect(
        (await delete.execute(
          const EntityQuery(params: <String, Object?>{'id': 'missing'}),
          context,
        )).isErr,
        isTrue,
      );

      // ignore: avoid_print -- Example verification runner contract.
      print(
        '[PASS] REQ-07: Notification request repository, query & CRUD use cases',
      );
    },
  );

  test(
    'REQ-08: In-memory adapters (v1/v2) & permission-gated NotificationService',
    () async {
      // 1. Denied permission produces Err(PolicyDeniedFailure).
      final deniedPermissions = PermissionService(
        port: InMemoryPermissionAdapter()
          ..setPromptOutcome('notifications', PermissionStatus.denied),
      );
      final deniedService = NotificationService(
        port: InMemoryNotificationAdapter(),
        permissions: deniedPermissions,
        inbox: NotificationInboxService(),
      );
      final deniedNow = await deniedService.showNow(
        id: 'denied-1',
        title: 'Blocked',
        body: 'Should not deliver',
        context: context,
      );
      expect(deniedNow.isErr, isTrue);
      expect(deniedNow.errorOrNull, isA<PolicyDeniedFailure>());

      final deniedSched = await deniedService.showScheduled(
        id: 'denied-2',
        title: 'Blocked',
        body: 'Should not schedule',
        scheduledAt: 5000,
        context: context,
      );
      expect(deniedSched.isErr, isTrue);
      expect(deniedSched.errorOrNull, isA<PolicyDeniedFailure>());

      // 2. Granted permission over v1 & v2 adapters.
      final grantedPermissions = PermissionService(
        port: InMemoryPermissionAdapter()
          ..setPromptOutcome('notifications', PermissionStatus.granted),
      );
      for (final adapter in <InMemoryNotificationAdapter>[
        InMemoryNotificationAdapter(),
        InMemoryNotificationAdapterV2(),
      ]) {
        final inbox = NotificationInboxService(port: adapter);
        final service = NotificationService(
          port: adapter,
          permissions: grantedPermissions,
          inbox: inbox,
        );

        expect(
          (await service.showNow(
            id: 'now-1',
            title: 'Immediate',
            body: 'Delivered now',
            context: context,
          )).isOk,
          isTrue,
        );
        expect((await inbox.list(context: context)).valueOrNull, hasLength(1));

        expect(
          (await service.showScheduled(
            id: 'sched-1',
            title: 'Later',
            body: 'Not yet delivered',
            scheduledAt: 5000,
            context: context,
          )).isOk,
          isTrue,
        );
        // Scheduled does NOT appear in inbox until delivery.
        expect((await inbox.list(context: context)).valueOrNull, hasLength(1));
        expect((await service.pending(context)).valueOrNull, hasLength(1));

        expect(await adapter.deliverDue(4999), 0);
        expect(await adapter.deliverDue(5000), 1);
        expect((await service.pending(context)).valueOrNull, isEmpty);
        expect((await service.delivered(context)).valueOrNull, hasLength(2));

        // Cancel / cancelAll / badge tracking.
        expect(
          (await service.showScheduled(
            id: 'sched-2',
            title: 'Cancel me',
            body: 'Pending',
            scheduledAt: 9000,
            context: context,
          )).isOk,
          isTrue,
        );
        expect((await service.cancel('sched-2', context)).valueOrNull, isTrue);
        await service.cancelAll(context);
        await adapter.setBadgeCount(7, context);
        expect(adapter.badgeCount, 7);
      }

      // Exercise v2-only surface.
      final v2 = InMemoryNotificationAdapterV2();
      expect(
        (await v2.registerChannel(
          const NotificationChannel(id: 'alerts', name: 'Alerts'),
          context,
        )).isOk,
        isTrue,
      );
      expect((await v2.channels(context)).valueOrNull, hasLength(1));
      final seen = <NotificationInteraction>[];
      final unsub = v2.onInteraction(seen.add);
      v2.emitInteraction(
        const NotificationInteraction(
          notificationId: 'v2-1',
          actionId: 'ack',
          timestamp: 42,
        ),
      );
      unsub();
      expect(seen, hasLength(1));

      // ignore: avoid_print -- Example verification runner contract.
      print('[PASS] REQ-08: In-memory adapters (v1/v2) & permission gating');
    },
  );

  test(
    'REQ-09: Inbox stores, filter, monotonic reconciliation & persistence',
    () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'notif_example_inbox_',
      );
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final filePath = '${tempDir.path}/inbox.json';

      final port = InMemoryNotificationAdapter();
      final fileStore = FileNotificationInboxStore(filePath);
      final inbox = NotificationInboxService(store: fileStore, port: port);

      await inbox.ingest(
        const PendingNotification(
          id: 'n1',
          title: 'First',
          body: 'Body 1',
          deeplink: 'app://1',
        ),
        receivedAt: 1000,
        context: context,
      );
      await inbox.ingest(
        const PendingNotification(
          id: 'n2',
          title: 'Second',
          body: 'Body 2',
          deeplink: 'app://2',
        ),
        receivedAt: 2000,
        context: context,
      );

      // Filter: InboxListFilter enum has `all` and `unread`.
      expect((await inbox.list(context: context)).valueOrNull!.first.id, 'n2');
      expect(
        (await inbox.markRead('n2', context)).valueOrNull?.readAt,
        isNotNull,
      );
      expect(
        (await inbox.list(
          filter: InboxListFilter.unread,
          context: context,
        )).valueOrNull!.map((e) => e.id),
        equals(<String>['n1']),
      );
      expect((await inbox.unreadCount(context)).valueOrNull, 1);

      // markUnread clears readAt on disk.
      await inbox.markUnread('n2', context);
      final reopenedForUnread = FileNotificationInboxStore(filePath);
      expect((await reopenedForUnread.get('n2'))?.readAt, isNull);

      // Re-mark n2 read, then reconcile against stale remote unread copy + tombstone.
      await inbox.markRead('n2', context);
      final remote = <InboxNotification>[
        InboxNotification.fromTrusted(
          id: 'n2',
          title: 'Second (edited)',
          body: 'Body 2 edited',
          deeplink: 'app://2',
          payload: const <String, Object?>{},
          importance: NotificationImportance.default_,
          receivedAt: 2000,
          readAt: null, // stale remote unread must NOT resurrect n2
        ),
        InboxNotification.fromTrusted(
          id: 'n3',
          title: 'Third',
          body: 'Body 3',
          deeplink: 'app://3',
          payload: const <String, Object?>{},
          importance: NotificationImportance.high,
          receivedAt: 3000,
          readAt: null,
        ),
      ];
      final summary = (await inbox.reconcile(
        remote,
        removedIds: const <String>['n1'],
        context: context,
      )).valueOrNull!;
      expect(summary.added, 1);
      expect(summary.addedUnread, 1);
      expect(summary.contentUpdated, 1);
      expect(summary.removed, 1);

      // Reload fresh store from disk to verify atomic JSON persistence.
      final reloaded = FileNotificationInboxStore(filePath);
      final reloadedEntries = await reloaded.list();
      expect(reloadedEntries.map((e) => e.id), equals(<String>['n3', 'n2']));
      expect(reloadedEntries.last.title, 'Second (edited)');
      expect(reloadedEntries.last.readAt, isNotNull);
      expect(File('$filePath.tmp').existsSync(), isFalse);

      // Batch markAllRead & delete/deleteAll.
      expect((await inbox.markAllRead(context)).valueOrNull, 1);
      expect((await inbox.delete('n3', context)).valueOrNull, isTrue);
      expect((await inbox.deleteAll(context)).valueOrNull, 1);
      expect((await inbox.syncBadge(context)).isOk, isTrue);
      expect(port.badgeCount, 0);

      // InMemoryNotificationInboxStore smoke check.
      final memStore = InMemoryNotificationInboxStore();
      await memStore.upsertAll(remote);
      expect(await memStore.list(), hasLength(2));

      // ignore: avoid_print -- Example verification runner contract.
      print(
        '[PASS] REQ-09: Inbox stores, filter, reconciliation & persistence',
      );
    },
  );

  test(
    'REQ-10: Engagement reporters & NotificationsModule lifecycle',
    () async {
      final receivedRequests = <Map<String, Object?>>[];
      var returnStatus = 200;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        receivedRequests.add(jsonDecode(body) as Map<String, Object?>);
        request.response.statusCode = returnStatus;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          returnStatus == 200
              ? jsonEncode(<String, Object?>{
                  'data': <String, Object?>{
                    'trackNotificationEngagement': <String, Object?>{'id': '1'},
                  },
                })
              : jsonEncode(<String, Object?>{'errors': <Object?>[]}),
        );
        await request.response.close();
      });

      final event = NotificationEngagementEvent(
        notificationId: 'eng-1',
        deeplink: 'app://eng/1',
        action: NotificationEngagementAction.opened,
        timestamp: 123456,
      );
      // TestWidgetsFlutterBinding installs a mock HttpOverrides that returns
      // HTTP 400 for real sockets; run the loopback calls under a clean
      // HttpOverrides so VendureEngagementReporter hits 127.0.0.1.
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = http.Client();
        addTearDown(client.close);
        final endpoint = Uri.parse('http://127.0.0.1:${server.port}/shop-api');
        final vendure = vendureEngagementReporter(
          client: client,
          endpoint: endpoint,
        );
        expect(vendure, isA<VendureEngagementReporter>());

        expect(await vendure.report(event), isTrue);
        expect(receivedRequests, hasLength(1));

        returnStatus = 500;
        expect(await vendure.report(event), isFalse);
      }, _RealLoopbackHttpOverrides());

      // FaultTolerantEngagementReporter absorbs throwing reporters.
      final tolerant = FaultTolerantEngagementReporter(
        _ThrowingEngagementReporter(),
      );
      final recordedErrors = <Object>[];
      tolerant.onError = (_, error) => recordedErrors.add(error);
      expect(await tolerant.report(event), isFalse);
      expect(tolerant.failures, 1);
      expect(recordedErrors, hasLength(1));

      // Only actionId == 'default' emits `opened` via NotificationsModule.
      final recorder = RecordingEngagementReporter();
      final module = NotificationsModule(
        port: InMemoryNotificationAdapter(),
        permissions: PermissionService(
          port: InMemoryPermissionAdapter()
            ..setPromptOutcome('notifications', PermissionStatus.granted),
        ),
        engagement: recorder,
      );
      expect(module.dependsOn, contains('zuraffa_permissions'));
      expect((await module.start(context)).isOk, isTrue);

      await module.service.showNow(
        id: 'tap-1',
        title: 'Action test',
        body: 'Body',
        deeplink: 'app://orders/99',
        context: context,
      );

      // Custom action button & quick reply must NOT emit `opened`.
      final ackLink = await module.service.handleTap(
        const NotificationInteraction(
          notificationId: 'tap-1',
          actionId: 'ack',
          timestamp: 100,
        ),
        context,
      );
      expect(ackLink.valueOrNull, 'app://orders/99');
      expect(recorder.events, isEmpty);

      final replyLink = await module.service.handleTap(
        const NotificationInteraction(
          notificationId: 'tap-1',
          actionId: 'reply',
          text: 'On it',
          timestamp: 200,
        ),
        context,
      );
      expect(replyLink.valueOrNull, 'app://orders/99');
      expect(recorder.events, isEmpty);

      // Default body tap emits `opened`.
      final defaultLink = await module.service.handleTap(
        const NotificationInteraction(
          notificationId: 'tap-1',
          actionId: 'default',
          timestamp: 300,
        ),
        context,
      );
      expect(defaultLink.valueOrNull, 'app://orders/99');
      expect(recorder.events, hasLength(1));
      expect(
        recorder.events.single.action,
        NotificationEngagementAction.opened,
      );

      // Unknown ID degrades gracefully.
      final missingLink = await module.service.handleTap(
        const NotificationInteraction(
          notificationId: 'unknown-id',
          actionId: 'default',
          timestamp: 400,
        ),
        context,
      );
      expect(missingLink.isOk && missingLink.valueOrNull == null, isTrue);

      // Failing engagement reporter never breaks navigation.
      final resilientInbox = NotificationInboxService(
        engagement: _ThrowingEngagementReporter(),
      );
      await resilientInbox.ingest(
        const PendingNotification(
          id: 'fail-1',
          title: 'Resilient',
          body: 'Body',
          deeplink: 'app://safe',
        ),
        context: context,
      );
      final safeLink = await resilientInbox.handleTap(
        const NotificationInteraction(
          notificationId: 'fail-1',
          actionId: 'default',
          timestamp: 500,
        ),
        context,
      );
      expect(safeLink.valueOrNull, 'app://safe');
      expect(resilientInbox.engagementFailures, 1);

      // stop() closes router; restart gets a fresh live router.
      final firstRouter = notificationTapRouter;
      await module.stop();
      expect(firstRouter.isClosed, isTrue);
      expect((await module.start(context)).isOk, isTrue);
      expect(identical(notificationTapRouter, firstRouter), isFalse);
      await module.stop();

      // ignore: avoid_print -- Example verification runner contract.
      print(
        '[PASS] REQ-10: Engagement reporters & NotificationsModule lifecycle',
      );
      // ignore: avoid_print -- Example verification runner contract.
      print('ALL CHECKS PASSED');
    },
  );
}
