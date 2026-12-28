// Offline verification suite for zuraffa_notifications_ios (REQ-05).
import 'package:flutter/services.dart' as services;
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_ios/zuraffa_notifications_ios.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

class _TestChannelMessenger implements NotificationMessenger {
  _TestChannelMessenger(this._channel);

  final services.MethodChannel _channel;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on services.MissingPluginException {
      throw MissingPluginException(method);
    }
  }

  @override
  void setMethodCallHandler(
    Future<Object?> Function(String method, Object? arguments)? handler,
  ) {
    _channel.setMethodCallHandler(
      handler == null ? null : (call) => handler(call.method, call.arguments),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = services.MethodChannel(
    MethodChannelZuraffaNotifications.channelName,
  );
  final context = ZfaContext.root();
  late List<(String, Object?)> calls;
  late bool throwPlatformError;

  setUp(() async {
    calls = <(String, Object?)>[];
    throwPlatformError = false;
    await platformNotificationPorts.resetForTesting();
    await notificationTapRouters.resetForTesting();
    notificationMessenger = _TestChannelMessenger(channel);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add((call.method, call.arguments));
          if (throwPlatformError && call.method == 'cancelNotification') {
            throw services.PlatformException(
              code: 'channel-error',
              message: 'native failure',
            );
          }
          switch (call.method) {
            case 'cancelNotification':
              return true;
            case 'getPendingNotifications':
              return <Object?>[
                <String, Object?>{
                  'id': 'ios-1',
                  'title': 'iOS title',
                  'body': 'iOS body',
                  'importance': 'high',
                },
              ];
            case 'getDeliveredNotifications':
              return <Object?>[
                <String, Object?>{
                  'id': 'ios-1',
                  'title': 'iOS title',
                  'body': 'iOS body',
                  'importance': 'high',
                },
              ];
            default:
              return null;
          }
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    notificationMessenger = const UnavailableNotificationMessenger();
    await platformNotificationPorts.resetForTesting();
    await notificationTapRouters.resetForTesting();
  });

  test(
    'REQ-05: ZuraffaNotificationsIOS registers and bridges offline',
    () async {
      ZuraffaNotificationsIOS.registerWith();
      ZuraffaNotificationsIOS.registerWith();

      expect(
        ZuraffaNotificationsPlatform.instance,
        isA<MethodChannelZuraffaNotifications>(),
      );
      final port = platformNotificationPorts.port;
      expect(port, isA<MethodChannelNotificationAdapter>());

      await ZuraffaNotificationsPlatform.instance.listenForTaps();

      final taps = <NotificationInteraction>[];
      final sub = ZuraffaNotificationsPlatform.instance.taps.listen(taps.add);
      addTearDown(sub.cancel);

      const notification = PendingNotification(
        id: 'ios-1',
        title: 'iOS title',
        body: 'iOS body',
        deeplink: 'app://ios/1',
        importance: NotificationImportance.high,
      );
      expect((await port.show(notification, context)).isOk, isTrue);
      expect((await port.pending(context)).valueOrNull!.single.id, 'ios-1');
      expect((await port.delivered(context)).valueOrNull!.single.id, 'ios-1');
      expect((await port.setBadgeCount(2, context)).isOk, isTrue);
      expect((await port.cancel('ios-1', context)).valueOrNull, isTrue);
      expect((await port.cancelAll(context)).isOk, isTrue);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(
              const services.MethodCall('onNotificationTap', <String, Object?>{
                'id': 'ios-1',
                'actionId': 'reply',
                'deeplink': 'app://ios/1',
                'text': 'Confirmed on iOS',
              }),
            ),
            (_) {},
          );
      await Future<void>.delayed(Duration.zero);

      expect(taps, hasLength(1));
      expect(taps.single.notificationId, 'ios-1');
      expect(taps.single.actionId, 'reply');
      expect(taps.single.deeplink, 'app://ios/1');
      expect(taps.single.text, 'Confirmed on iOS');

      throwPlatformError = true;
      final failure = await port.cancel('ios-1', context);
      expect(failure.isErr, isTrue);
      expect(failure.errorOrNull, isA<AppFailure>());

      expect(
        calls.map((c) => c.$1),
        containsAll(<String>[
          'showNotification',
          'getPendingNotifications',
          'getDeliveredNotifications',
          'setBadgeCount',
          'cancelNotification',
          'cancelAllNotifications',
        ]),
      );

      await ZuraffaNotificationsPlatform.instance.dispose();
      // ignore: avoid_print -- Example verification runner contract.
      print('[PASS] REQ-05: zuraffa_notifications_ios');
      // ignore: avoid_print -- Example verification runner contract.
      print('ALL CHECKS PASSED');
    },
  );
}
