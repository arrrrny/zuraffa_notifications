import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// A messenger that records invocations and lets the test drive the
/// native→Dart handler, so the protocol is exercised without Flutter.
class _FakeMessenger implements NotificationMessenger {
  final List<(String, Object?)> invocations = <(String, Object?)>[];
  Future<Object?> Function(String method, Object? arguments)? _handler;

  bool get hasHandler => _handler != null;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    invocations.add((method, arguments));
    return null;
  }

  @override
  void setMethodCallHandler(
    Future<Object?> Function(String method, Object? arguments)? handler,
  ) {
    _handler = handler;
  }

  Future<Object?> deliver(String method, Object? arguments) async {
    final handler = _handler;
    return handler == null ? null : handler(method, arguments);
  }
}

void main() {
  final context = ZfaContext.root();
  late _FakeMessenger messenger;

  setUp(() {
    messenger = _FakeMessenger();
    notificationMessenger = messenger;
    // Bind the channel implementation: in a bare test environment no
    // platform package runs registerWith, so the adapter would otherwise
    // default to the no-op DefaultZuraffaNotificationsPlatform and the
    // show-path tests never reach the messenger (issue #12).
    ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
  });

  tearDown(() async {
    notificationMessenger = const UnavailableNotificationMessenger();
    await notificationTapRouters.resetForTesting();
  });

  test('show() rides actions onto the showNotification wire map', () async {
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

    expect(messenger.invocations, hasLength(1));
    final (method, arguments) = messenger.invocations.single;
    expect(method, 'showNotification');
    final args = Map<String, Object?>.from(arguments! as Map);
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
    final adapter = MethodChannelNotificationAdapter();
    await adapter.show(
      const PendingNotification(id: 'n2', title: 't', body: 'b'),
      context,
    );

    final args = Map<String, Object?>.from(
      messenger.invocations.single.$2! as Map,
    );
    expect(args.containsKey('actions'), isFalse);
  });

  test(
    'listenForTaps surfaces the typed text from a text-input action',
    () async {
      final taps = <NotificationInteraction>[];
      final platform = MethodChannelZuraffaNotifications();
      final sub = platform.taps.listen(taps.add);
      addTearDown(sub.cancel);
      addTearDown(platform.dispose);

      await platform.listenForTaps();
      expect(messenger.hasHandler, isTrue);

      await messenger.deliver('onNotificationTap', {
        'id': 'n3',
        'actionId': 'reply',
        'deeplink': 'zikzak://inbox',
        'text': 'Ship it',
      });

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

      await first.listenForTaps();
      await second.listenForTaps();
      await first.dispose();

      await messenger.deliver('onNotificationTap', {
        'id': 'n5',
        'actionId': 'default',
      });

      await Future<void>.delayed(Duration.zero);
      expect(
        taps,
        hasLength(1),
        reason: 'the second instance still owns the wiring',
      );

      await second.dispose();
      expect(
        messenger.hasHandler,
        isFalse,
        reason: 'the last owner releases the shared handler',
      );
    },
  );

  test('plain body taps keep text null', () async {
    final taps = <NotificationInteraction>[];
    final platform = MethodChannelZuraffaNotifications();
    final sub = platform.taps.listen(taps.add);
    addTearDown(sub.cancel);
    addTearDown(platform.dispose);

    await platform.listenForTaps();
    await messenger.deliver('onNotificationTap', {
      'id': 'n4',
      'actionId': 'default',
    });

    await Future<void>.delayed(Duration.zero);
    expect(taps, hasLength(1));
    expect(taps.single.actionId, 'default');
    expect(taps.single.text, isNull);
  });
}
