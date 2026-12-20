import 'dart:async';
import 'dart:io';

// Flutter 3.50 deprecates material.dart in favour of material_ui; the example
// keeps the stable Material API until that migration lands.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';
import 'package:zuraffa_permissions_macos/zuraffa_permissions_macos.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The notification OS implementations are endorsed default packages of
  // `zuraffa_notifications`, so the generated plugin registrant wires the
  // right one per platform. zuraffa_permissions is not endorsed yet, so its
  // macOS adapter is still registered explicitly.
  ZuraffaPermissionsMacOS.registerWith();
  // The platform interface is kernel-only: install this Flutter host's
  // MethodChannel messenger before any channel call.
  installNotificationMessenger();
  // Wire tap forwarding AFTER the binding is initialized.
  unawaited(ZuraffaNotificationsPlatform.instance.listenForTaps());
  runApp(const NotifExampleApp());
  // Headless verification: ZURAFFA_NOTIF_SELFTEST=1 sends a real
  // notification a few seconds after launch so agents/CI can confirm the
  // native stack end to end without clicking the UI.
  unawaited(_selfTestIfRequested());
}

Future<void> _selfTestIfRequested() async {
  if (Platform.environment['ZURAFFA_NOTIF_SELFTEST'] != '1') return;
  final notifications = NotificationService();
  await Future<void>.delayed(const Duration(seconds: 3));
  final result = await notifications.showNow(
    id: 'selftest-${DateTime.now().millisecondsSinceEpoch}',
    title: 'Zuraffa self-test',
    body: 'Sent via ZURAFFA_NOTIF_SELFTEST=1',
    context: ZfaContext.root(),
  );
  debugPrint('[NotifExample] selftest send result: ${result.isOk}');
}

class NotifExampleApp extends StatelessWidget {
  const NotifExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zuraffa Notifications Example',
    theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
    home: const NotifHome(),
  );
}

class NotifHome extends StatefulWidget {
  const NotifHome({super.key});

  @override
  State<NotifHome> createState() => _NotifHomeState();
}

class _NotifHomeState extends State<NotifHome> {
  final _notifications = NotificationService();
  final _context = ZfaContext.root();
  String _status = 'Tap a button';
  int _counter = 0;

  Future<void> _updateStatus(String msg) async {
    setState(() => _status = msg);
  }

  Future<void> _requestPermission() async {
    await _updateStatus('Requesting permission...');
    debugPrint('[NotifExample] ensurePermission() calling...');
    final granted = await _notifications.ensurePermission(_context);
    debugPrint('[NotifExample] ensurePermission() returned: $granted');
    await _updateStatus(
      granted.valueOrNull == true ? 'Permission GRANTED' : 'Permission DENIED',
    );
  }

  Future<void> _checkStatus() async {
    await _updateStatus('Checking...');
    final status = await _notifications.permissions.check(
      'notifications',
      _context,
    );
    await _updateStatus('Status: $status');
  }

  Future<void> _showNotification() async {
    _counter++;
    await _updateStatus('Sending notification #$_counter...');
    final result = await _notifications.showNow(
      id: 'test-$_counter',
      title: 'Zuraffa Notifications',
      body: 'Notification #$_counter from the example app',
      context: _context,
    );
    await _updateStatus(
      result.isOk ? 'Sent #$_counter' : 'Blocked: ${result.errorOrNull}',
    );
  }

  Future<void> _showScheduled() async {
    final at = DateTime.now().add(const Duration(seconds: 5));
    await _updateStatus('Scheduling for ${at.second}s from now...');
    final result = await _notifications.showScheduled(
      id: 'scheduled-${DateTime.now().millisecondsSinceEpoch}',
      title: 'Scheduled',
      body: 'Fires at ${at.hour}:${at.minute}:${at.second}',
      scheduledAt: at.millisecondsSinceEpoch,
      context: _context,
    );
    await _updateStatus(
      result.isOk ? 'Scheduled' : 'Blocked: ${result.errorOrNull}',
    );
  }

  Future<void> _cancelAll() async {
    await _notifications.cancelAll(_context);
    await _updateStatus('Cancelled all');
  }

  Future<void> _listPending() async {
    final pending =
        (await _notifications.pending(_context)).valueOrNull ?? const [];
    await _updateStatus(
      'Pending: ${pending.length} — ${pending.map((n) => n.id).join(", ")}',
    );
  }

  @override
  void initState() {
    super.initState();
    // Request permission on first launch
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestPermission());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Zuraffa Notifications')),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_status, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ElevatedButton(
                onPressed: _requestPermission,
                child: const Text('Request Permission'),
              ),
              ElevatedButton(
                onPressed: _checkStatus,
                child: const Text('Check Status'),
              ),
              ElevatedButton(
                onPressed: _showNotification,
                child: const Text('Send Now'),
              ),
              ElevatedButton(
                onPressed: _showScheduled,
                child: const Text('Schedule +5s'),
              ),
              ElevatedButton(
                onPressed: _cancelAll,
                child: const Text('Cancel All'),
              ),
              ElevatedButton(
                onPressed: _listPending,
                child: const Text('List Pending'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
