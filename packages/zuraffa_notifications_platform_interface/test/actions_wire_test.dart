import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

void main() {
  final context = ZfaContext.root();
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Bind the channel implementation — in a bare test environment no
    // platform package runs registerWith, so the adapter would otherwise
    // default to the no-op DefaultZuraffaNotificationsPlatform and the
    // show-path tests never reach the mocked channel (issue #12).
    ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          MethodChannelZuraffaNotifications.channel,
          null,
        );
  });

  MethodCall? lastOutgoing;

  void stubChannel() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannelZuraffaNotifications.channel, (
          call,
        ) async {
          lastOutgoing = call;
          return null;
        });
  }

  test('show() rides actions onto the showNotification wire map', () async {
    stubChannel();

    final adapter = MethodChannelNotificationAdapter();
    await adapter.show(
      const PendingNotification(
        id: 'n1',
        title: 'Pierre',
        body: 'needs your ATTENTION',
        actions: [
          NotificationAction(
            id: 'reply',
            title: 'Reply',
            textInput: true,
            placeholder: 'Type a reply',
          ),
          NotificationAction(id: 'ack', title: 'Ack', opensApp: false),
        ],
      ),
      context,
    );

    expect(lastOutgoing, isNotNull);
    expect(lastOutgoing!.method, 'showNotification');
    final args = Map<String, Object?>.from(lastOutgoing!.arguments as Map);
    final actions = (args['actions'] as List).cast<Map<Object?, Object?>>();
    expect(actions, hasLength(2));

    final reply = Map<String, Object?>.from(actions.first);
    expect(reply['id'], 'reply');
    expect(reply['title'], 'Reply');
    expect(reply['opensApp'], true);
    expect(reply['textInput'], true);
    expect(reply['placeholder'], 'Type a reply');

    final ack = Map<String, Object?>.from(actions.last);
    expect(ack['id'], 'ack');
    expect(ack['title'], 'Ack');
    expect(ack['opensApp'], false);
    expect(ack['textInput'], false);
    expect(ack.containsKey('placeholder'), isFalse);
  });

  test('a notification without actions omits the actions key', () async {
    stubChannel();

    final adapter = MethodChannelNotificationAdapter();
    await adapter.show(
      const PendingNotification(id: 'n2', title: 't', body: 'b'),
      context,
    );

    final args = Map<String, Object?>.from(lastOutgoing!.arguments as Map);
    expect(args.containsKey('actions'), isFalse);
  });

  test(
    'listenForTaps surfaces the typed text from a text-input action',
    () async {
      final taps = <NotificationInteraction>[];
      final platform = MethodChannelZuraffaNotifications();
      final sub = platform.taps.listen(taps.add);
      addTearDown(sub.cancel);
      addTearDown(notificationTapRouters.resetForTesting);

      await platform.listenForTaps();

      final data = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onNotificationTap', {
          'id': 'n3',
          'actionId': 'reply',
          'deeplink': 'zikzak://inbox',
          'text': 'Ship it',
        }),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            MethodChannelZuraffaNotifications.channel.name,
            data,
            (_) {},
          );

      await Future<void>.delayed(Duration.zero);
      expect(taps, hasLength(1));
      expect(taps.single.notificationId, 'n3');
      expect(taps.single.actionId, 'reply');
      expect(taps.single.deeplink, 'zikzak://inbox');
      expect(taps.single.text, 'Ship it');
    },
  );

  test(
    'disposing one instance keeps the shared handler for the others',
    () async {
      final taps = <NotificationInteraction>[];
      final first = MethodChannelZuraffaNotifications();
      final second = MethodChannelZuraffaNotifications();
      final sub = notificationTapRouter.taps.listen(taps.add);
      addTearDown(sub.cancel);
      addTearDown(notificationTapRouters.resetForTesting);

      await first.listenForTaps();
      await second.listenForTaps();
      await first.dispose();

      final data = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onNotificationTap', {
          'id': 'n5',
          'actionId': 'default',
        }),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            MethodChannelZuraffaNotifications.channel.name,
            data,
            (_) {},
          );

      await Future<void>.delayed(Duration.zero);
      expect(
        taps,
        hasLength(1),
        reason: 'the second instance still owns the wiring',
      );

      await second.dispose();
    },
  );

  test('plain body taps keep text null', () async {
    final taps = <NotificationInteraction>[];
    final platform = MethodChannelZuraffaNotifications();
    final sub = platform.taps.listen(taps.add);
    addTearDown(sub.cancel);
    addTearDown(notificationTapRouters.resetForTesting);

    await platform.listenForTaps();

    final data = const StandardMethodCodec().encodeMethodCall(
      const MethodCall('onNotificationTap', {
        'id': 'n4',
        'actionId': 'default',
      }),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          MethodChannelZuraffaNotifications.channel.name,
          data,
          (_) {},
        );

    await Future<void>.delayed(Duration.zero);
    expect(taps, hasLength(1));
    expect(taps.single.actionId, 'default');
    expect(taps.single.text, isNull);
  });
}
