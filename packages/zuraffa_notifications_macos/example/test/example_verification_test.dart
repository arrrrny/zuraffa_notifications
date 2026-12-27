// Offline verification suite for zuraffa_notifications_macos (REQ-05).
import 'package:flutter/services.dart' as services;
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_macos/zuraffa_notifications_macos.dart';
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
                  'id': 'macos-1',
                  'title': 'macOS title',
                  'body': 'macOS body',
                  'importance': 'high',
                },
              ];
            case 'getDeliveredNotifications':
              return <Object?>[
                <String, Object?>{
                  'id': 'macos-1',
                  'title': 'macOS title',
                  'body': 'macOS body',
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
    'REQ-05: ZuraffaNotificationsMacOS registers and bridges offline',
    () async {
      ZuraffaNotificationsMacOS.registerWith();
      ZuraffaNotificationsMacOS.registerWith();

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
        id: 'macos-1',
        title: 'macOS title',
        body: 'macOS body',
        deeplink: 'app://macos/1',
        importance: NotificationImportance.high,
      );
      expect((await port.show(notification, context)).isOk, isTrue);
      expect((await port.pending(context)).valueOrNull!.single.id, 'macos-1');
      expect((await port.delivered(context)).valueOrNull!.single.id, 'macos-1');
      expect((await port.setBadgeCount(1, context)).isOk, isTrue);
      expect((await port.cancel('macos-1', context)).valueOrNull, isTrue);
      expect((await port.cancelAll(context)).isOk, isTrue);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(
              const services.MethodCall('onNotificationTap', <String, Object?>{
                'id': 'macos-1',
                'actionId': 'reply',
                'deeplink': 'app://macos/1',
                'text': 'Confirmed on macOS',
              }),
            ),
            (_) {},
          );
      await Future<void>.delayed(Duration.zero);

      expect(taps, hasLength(1));
      expect(taps.single.notificationId, 'macos-1');
      expect(taps.single.actionId, 'reply');
      expect(taps.single.deeplink, 'app://macos/1');
      expect(taps.single.text, 'Confirmed on macOS');

      throwPlatformError = true;
      final failure = await port.cancel('macos-1', context);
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
      print('[PASS] REQ-05: zuraffa_notifications_macos');
      // ignore: avoid_print -- Example verification runner contract.
      print('ALL CHECKS PASSED');
    },
  );
}
