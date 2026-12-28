// Self-verifying pure-Dart example for zuraffa_notifications_platform_interface.
// Covers REQ-02 (shared contract types, tap router, registries),
// REQ-03 (MethodChannel protocol, wire codec, error mapping), and
// REQ-04 (platform conformance subject & lifecycle module).
//
// Run with:
//   dart run bin/zuraffa_notifications_platform_interface_example.dart
import 'dart:async';
import 'dart:io';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_platform_interface/testing.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart'
    as contract;
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

void _check(bool condition, String message) {
  if (!condition) {
    throw StateError('Assertion failed: $message');
  }
}

class _FakeNotificationMessenger implements NotificationMessenger {
  final List<(String, Object?)> invocations = <(String, Object?)>[];
  Future<Object?> Function(String method, Object? arguments)? _handler;
  Object? Function(String method, Object? arguments)? onInvoke;

  bool get hasHandler => _handler != null;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    invocations.add((method, arguments));
    final callback = onInvoke;
    if (callback != null) {
      return callback(method, arguments) as T?;
    }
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

class _RecordingPortV2 extends NotificationPortV2 {
  final List<PendingNotification> shown = <PendingNotification>[];
  final List<NotificationChannel> registeredChannels = <NotificationChannel>[];
  final List<void Function(NotificationInteraction)> _listeners =
      <void Function(NotificationInteraction)>[];
  int badgeCount = 0;

  @override
  Future<void> dispose() async {}

  @override
  Future<Result<void, AppFailure>> show(
    PendingNotification notification,
    ZfaContext context,
  ) async {
    shown.add(notification);
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<bool, AppFailure>> cancel(
    String id,
    ZfaContext context,
  ) async => const Ok<bool, AppFailure>(false);

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async =>
      const Ok<void, AppFailure>(null);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> pending(
    ZfaContext context,
  ) async =>
      const Ok<List<PendingNotification>, AppFailure>(<PendingNotification>[]);

  @override
  Future<Result<List<PendingNotification>, AppFailure>> delivered(
    ZfaContext context,
  ) async => Ok<List<PendingNotification>, AppFailure>(List.of(shown));

  @override
  Future<Result<void, AppFailure>> setBadgeCount(
    int count,
    ZfaContext context,
  ) async {
    badgeCount = count;
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<NotificationChannel>, AppFailure>> channels(
    ZfaContext context,
  ) async =>
      Ok<List<NotificationChannel>, AppFailure>(List.of(registeredChannels));

  @override
  Future<Result<void, AppFailure>> registerChannel(
    NotificationChannel channel,
    ZfaContext context,
  ) async {
    registeredChannels.add(channel);
    return const Ok<void, AppFailure>(null);
  }

  @override
  void emitInteraction(NotificationInteraction interaction) {
    for (final listener in List.of(_listeners)) {
      listener(interaction);
    }
  }

  @override
  void Function() onInteraction(
    void Function(NotificationInteraction interaction) listener,
  ) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}

Future<void> _verifyReq02() async {
  final context = ZfaContext.root();
  await platformNotificationPorts.resetForTesting();
  await notificationTapRouters.resetForTesting();

  // Construct contract value types (imported from both contract & main barrel).
  const channel = contract.NotificationChannel(
    id: 'orders',
    name: 'Orders',
    description: 'Order status updates',
    importance: contract.NotificationImportance.high,
  );
  const plainAction = contract.NotificationAction(
    id: 'ack',
    title: 'Acknowledge',
    opensApp: false,
  );
  const replyAction = contract.NotificationAction(
    id: 'reply',
    title: 'Reply',
    textInput: true,
    placeholder: 'Write a quick reply',
  );
  const pending = contract.PendingNotification(
    id: 'n-contract-1',
    title: 'Order shipped',
    body: 'Track package #42',
    subtitle: 'Carrier update',
    category: 'orders',
    deeplink: 'app://orders/42',
    payload: <String, Object?>{'orderId': 42},
    importance: contract.NotificationImportance.high,
    scheduledAt: 1731000005000,
    actions: <NotificationAction>[plainAction, replyAction],
  );
  const interaction = contract.NotificationInteraction(
    notificationId: 'n-contract-1',
    actionId: 'reply',
    deeplink: 'app://orders/42',
    text: 'Thanks!',
    timestamp: 1731000009000,
  );
  _check(channel.id == 'orders', 'channel id');
  _check(pending.actions.length == 2, 'pending actions');
  _check(plainAction != replyAction, 'action equality');
  _check(interaction.text == 'Thanks!', 'interaction text');

  // Verify UnregisteredNotificationPort contract (safe no-op placeholder).
  final unregistered = platformNotificationPorts.port;
  _check(
    unregistered is contract.UnregisteredNotificationPort,
    'default registry slot is UnregisteredNotificationPort',
  );
  _check((await unregistered.show(pending, context)).isOk, 'unreg show Ok');
  _check(
    (await unregistered.cancel('n-contract-1', context)).valueOrNull == false,
    'unreg cancel Ok(false)',
  );
  _check((await unregistered.cancelAll(context)).isOk, 'unreg cancelAll Ok');
  _check(
    (await unregistered.pending(context)).valueOrNull!.isEmpty,
    'unreg pending empty',
  );
  _check(
    (await unregistered.delivered(context)).valueOrNull!.isEmpty,
    'unreg delivered empty',
  );
  _check(
    (await unregistered.setBadgeCount(3, context)).isOk,
    'unreg setBadgeCount Ok',
  );

  // Register a NotificationPortV2 and reset.
  final portV2 = _RecordingPortV2();
  platformNotificationPorts.register(portV2);
  _check(
    identical(platformNotificationPorts.port, portV2),
    'registered port returned by registry',
  );
  await portV2.registerChannel(channel, context);
  _check(
    (await portV2.channels(context)).valueOrNull!.single.id == 'orders',
    'v2 channel registered',
  );
  final seenV2 = <NotificationInteraction>[];
  final unsubV2 = portV2.onInteraction(seenV2.add);
  portV2.emitInteraction(interaction);
  unsubV2();
  portV2.emitInteraction(interaction);
  _check(seenV2.length == 1, 'v2 interaction unsubscribe works');
  await platformNotificationPorts.resetForTesting();
  _check(
    platformNotificationPorts.port is UnregisteredNotificationPort,
    'reset restores UnregisteredNotificationPort',
  );

  // Verify NotificationTapRouter round-trip & safe close/re-read.
  final firstRouter = notificationTapRouter;
  final seenTaps = <NotificationInteraction>[];
  final sub = firstRouter.taps.listen(seenTaps.add);
  firstRouter.add(interaction);
  await Future<void>.delayed(Duration.zero);
  _check(seenTaps.length == 1, 'tap delivered');
  _check(seenTaps.single.actionId == 'reply', 'tap actionId preserved');
  _check(seenTaps.single.deeplink == 'app://orders/42', 'tap deeplink');
  _check(seenTaps.single.text == 'Thanks!', 'tap text preserved');
  await sub.cancel();

  await notificationTapRouters.resetForTesting();
  _check(firstRouter.isClosed, 'first router closed after reset');
  // Adding after close must be a safe no-op (no Bad state).
  firstRouter.add(interaction);

  final secondRouter = notificationTapRouter;
  _check(!identical(firstRouter, secondRouter), 'fresh router after reset');
  _check(!secondRouter.isClosed, 'fresh router is open');
  await notificationTapRouters.resetForTesting();

  stdout.writeln(
    '[PASS] REQ-02: Shared contract types, tap router & registries '
    '(note: UnregisteredNotificationPort returns safe no-op Ok results per '
    'platform_notification_ports.dart contract)',
  );
}

Future<void> _verifyReq03() async {
  final context = ZfaContext.root();
  await notificationTapRouters.resetForTesting();

  // NotificationImportanceWire round-trip + unknown fallback.
  for (final value in NotificationImportance.values) {
    final wire = NotificationImportanceWire.fromIndex(value.index);
    final idx = NotificationImportanceWire.toIndex(wire);
    _check(idx == value.index, 'importance wire round-trip for $value');
  }
  _check(
    NotificationImportanceWire.toIndex('mystery_level') ==
        NotificationImportance.default_.index,
    'unknown wire importance falls back deterministically to default_',
  );

  // NotificationWireCodec round-trip (actions + textInput + placeholder).
  const sample = PendingNotification(
    id: 'wire-1',
    title: 'Wire title',
    body: 'Wire body',
    subtitle: 'Sub',
    category: 'cat',
    deeplink: 'app://item/9',
    payload: <String, Object?>{'k': 'v', 'n': 9},
    importance: NotificationImportance.high,
    scheduledAt: 1731000012000,
    actions: <NotificationAction>[
      NotificationAction(
        id: 'reply',
        title: 'Reply',
        textInput: true,
        placeholder: 'Reply here',
      ),
      NotificationAction(id: 'ack', title: 'Ack', opensApp: false),
    ],
  );
  final wireMap = NotificationWireCodec.toWireMap(sample);
  final decoded = NotificationWireCodec.fromWireMap(wireMap);
  _check(decoded.id == sample.id, 'wire id');
  _check(decoded.title == sample.title, 'wire title');
  _check(decoded.body == sample.body, 'wire body');
  _check(decoded.subtitle == sample.subtitle, 'wire subtitle');
  _check(decoded.category == sample.category, 'wire category');
  _check(decoded.deeplink == sample.deeplink, 'wire deeplink');
  _check(decoded.importance == sample.importance, 'wire importance');
  _check(decoded.scheduledAt == sample.scheduledAt, 'wire scheduledAt');
  _check(decoded.actions.length == 2, 'wire actions count');
  _check(decoded.actions.first.textInput, 'wire textInput');
  _check(decoded.actions.first.placeholder == 'Reply here', 'wire placeholder');

  final decodedAction = NotificationWireCodec.actionFromMap(
    const <Object?, Object?>{
      'id': 'open',
      'title': 'Open',
      'opensApp': true,
      'textInput': false,
    },
  );
  _check(decodedAction.id == 'open', 'actionFromMap id');

  final tapMissingText = NotificationWireCodec.tapFromMap(
    const <Object?, Object?>{'id': 'wire-1'},
    timestampMillis: 123,
  );
  _check(tapMissingText.actionId == 'default', 'tap default actionId');
  _check(tapMissingText.text == null, 'tap missing text -> null');

  final tapNullText = NotificationWireCodec.tapFromMap(const <Object?, Object?>{
    'id': 'wire-1',
    'actionId': 'reply',
    'text': null,
  }, timestampMillis: 124);
  _check(tapNullText.text == null, 'tap null text -> null');

  // UnavailableNotificationMessenger throws MissingPluginException.
  notificationMessenger = const UnavailableNotificationMessenger();
  final unavailableAdapter = MethodChannelNotificationAdapter(
    platform: MethodChannelZuraffaNotifications(),
  );
  final unavailRes = await unavailableAdapter.cancel('x', context);
  _check(unavailRes.isErr, 'unavailable messenger maps to Err');

  // DefaultZuraffaNotificationsPlatform safe fallbacks.
  final fallback = DefaultZuraffaNotificationsPlatform();
  await fallback.showNotification(wireMap);
  _check(!await fallback.cancelNotification('x'), 'default cancel false');
  await fallback.cancelAllNotifications();
  _check((await fallback.getPendingNotifications()).isEmpty, 'default pending');
  _check(
    (await fallback.getDeliveredNotifications()).isEmpty,
    'default delivered',
  );
  _check(!await fallback.openNotificationSettings(), 'default settings false');
  await fallback.registerChannel(<String, Object?>{'id': 'c', 'name': 'C'});
  await fallback.setBadgeCount(0);

  // Fake NotificationMessenger exercising MethodChannelZuraffaNotifications
  // & MethodChannelNotificationAdapter + error mapping.
  final fake = _FakeNotificationMessenger();
  notificationMessenger = fake;
  final channelPlatform = MethodChannelZuraffaNotifications();
  ZuraffaNotificationsPlatform.instance = channelPlatform;
  final adapter = MethodChannelNotificationAdapter(platform: channelPlatform);

  fake.onInvoke = (method, args) {
    switch (method) {
      case 'getPendingNotifications':
        return <Object?>[wireMap];
      case 'getDeliveredNotifications':
        return <Object?>[wireMap];
      case 'cancelNotification':
        return true;
      case 'openNotificationSettings':
        return true;
      default:
        return null;
    }
  };

  _check((await adapter.show(sample, context)).isOk, 'adapter show');
  _check(
    (await adapter.pending(context)).valueOrNull!.single.id == 'wire-1',
    'adapter pending',
  );
  _check(
    (await adapter.delivered(context)).valueOrNull!.single.id == 'wire-1',
    'adapter delivered',
  );
  _check(
    (await adapter.cancel('wire-1', context)).valueOrNull == true,
    'cancel',
  );
  _check((await adapter.cancelAll(context)).isOk, 'cancelAll');
  _check((await adapter.setBadgeCount(2, context)).isOk, 'setBadgeCount');
  _check(await channelPlatform.openNotificationSettings(), 'open settings');
  await channelPlatform.registerChannel(<String, Object?>{
    'id': 'alerts',
    'name': 'Alerts',
    'importance': 'high',
  });

  // Tap forwarding over fake messenger.
  final taps = <NotificationInteraction>[];
  final sub = channelPlatform.taps.listen(taps.add);
  await channelPlatform.listenForTaps();
  _check(fake.hasHandler, 'tap handler installed');
  await fake.deliver('onNotificationTap', <Object?, Object?>{
    'id': 'wire-1',
    'actionId': 'reply',
    'deeplink': 'app://item/9',
    'text': 'Got it',
  });
  await Future<void>.delayed(Duration.zero);
  _check(taps.length == 1 && taps.single.text == 'Got it', 'tap text received');
  await sub.cancel();

  // Error mapping: MissingPluginException and PlatformException -> Err(AppFailure).
  fake.onInvoke = (method, args) => throw MissingPluginException(method);
  final missingErr = await adapter.cancel('wire-1', context);
  _check(missingErr.isErr, 'MissingPluginException mapped to Err');
  _check(
    missingErr.errorOrNull!.code == 'platform_missing_plugin',
    'missing plugin code preserved (got ${missingErr.errorOrNull!.code})',
  );

  fake.onInvoke = (method, args) =>
      throw PlatformException(code: 'channel-error', message: 'boom');
  final platformErr = await adapter.cancel('wire-1', context);
  _check(platformErr.isErr, 'PlatformException mapped to Err');
  _check(
    platformErr.errorOrNull!.code == 'platform_channel_error',
    'platform error code preserved (got ${platformErr.errorOrNull!.code})',
  );

  await adapter.dispose();
  _check(!fake.hasHandler, 'dispose removed tap handler');
  notificationMessenger = const UnavailableNotificationMessenger();
  await notificationTapRouters.resetForTesting();

  stdout.writeln(
    '[PASS] REQ-03: MethodChannel protocol, wire codec & error mapping',
  );
}

Future<void> _verifyReq04() async {
  final fake = _FakeNotificationMessenger();
  notificationMessenger = fake;
  await platformNotificationPorts.resetForTesting();
  await notificationTapRouters.resetForTesting();

  final module = NotificationPlatformLifecycleModule();
  _check(
    module.id == 'zuraffa_notifications_platform_lifecycle',
    'lifecycle module id',
  );
  final subject = NotificationPlatformConformanceSubject(
    name: 'example_fake_platform',
    module: module,
    register: () {
      final platform = MethodChannelZuraffaNotifications();
      ZuraffaNotificationsPlatform.instance = platform;
      platformNotificationPorts.register(
        MethodChannelNotificationAdapter(platform: platform),
      );
    },
  );

  _check(subject.name == 'example_fake_platform', 'subject name');
  final registeredPort = subject.registerWith();
  _check(
    registeredPort is MethodChannelNotificationAdapter,
    'subject registerWith returns adapter',
  );
  _check(subject.platformErrors.length == 2, 'subject platformErrors map');

  // Cancelled context answers typed Err(CancelledFailure).
  final cancelledRes = await subject.invoke(subject.cancelledContext());
  _check(cancelledRes.isErr, 'cancelled context returns Err');

  // Live context hits fake messenger and returns Ok.
  fake.onInvoke = (method, args) => true;
  final liveRes = await subject.invoke(subject.liveContext());
  _check(liveRes.isOk && liveRes.valueOrNull == true, 'live context Ok(true)');

  // Lifecycle module start / stop / double-stop / restart idempotency.
  _check((await module.start(subject.liveContext())).isOk, 'first start');
  _check(subject.liveResourceCount == 1, 'tap router live after start');
  await module.stop();
  _check(subject.liveResourceCount == 0, 'tap router released after stop');
  await module.stop();
  _check(subject.liveResourceCount == 0, 'double stop is idempotent');

  _check((await module.start(subject.liveContext())).isOk, 'second start');
  _check(subject.liveResourceCount == 1, 'fresh router after restart');
  await module.stop();
  _check(subject.liveResourceCount == 0, 'released after second stop');

  notificationMessenger = const UnavailableNotificationMessenger();
  await platformNotificationPorts.resetForTesting();
  await notificationTapRouters.resetForTesting();

  stdout.writeln(
    '[PASS] REQ-04: Platform conformance subject & lifecycle module',
  );
}

Future<void> main() async {
  await _verifyReq02();
  await _verifyReq03();
  await _verifyReq04();
  stdout.writeln('ALL CHECKS PASSED');
}
