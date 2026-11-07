import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_macos/zuraffa_notifications_macos.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';
import 'package:zuraffa_permissions_macos/zuraffa_permissions_macos.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Explicitly register the platform adapters — the dartPluginClass
  // auto-registration doesn't always fire for path-overridden plugins.
  ZuraffaNotificationsMacOS.registerWith();
  ZuraffaPermissionsMacOS.registerWith();
  // Wire tap forwarding AFTER the binding is initialized.
  MethodChannelZuraffaNotifications.listenForTaps();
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
  final ok = await notifications.showNow(
    id: 'selftest-${DateTime.now().millisecondsSinceEpoch}',
    title: 'Zuraffa self-test',
    body: 'Sent via ZURAFFA_NOTIF_SELFTEST=1',
  );
  debugPrint('[NotifExample] selftest send result: $ok');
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
  String _status = 'Tap a button';
  int _counter = 0;

  Future<void> _updateStatus(String msg) async {
    setState(() => _status = msg);
  }

  Future<void> _requestPermission() async {
    await _updateStatus('Requesting permission...');
    debugPrint('[NotifExample] ensurePermission() calling...');
    final granted = await _notifications.ensurePermission();
    debugPrint('[NotifExample] ensurePermission() returned: $granted');
    await _updateStatus(granted ? 'Permission GRANTED' : 'Permission DENIED');
  }

  Future<void> _checkStatus() async {
    await _updateStatus('Checking...');
    final status = await _notifications.permissions.check('notifications');
    await _updateStatus('Status: $status');
  }

  Future<void> _showNotification() async {
    _counter++;
    await _updateStatus('Sending notification #$_counter...');
    final ok = await _notifications.showNow(
      id: 'test-$_counter',
      title: 'Zuraffa Notifications',
      body: 'Notification #$_counter from the example app',
    );
    await _updateStatus(ok ? 'Sent #$_counter' : 'Blocked (no permission)');
  }

  Future<void> _showScheduled() async {
    final at = DateTime.now().add(const Duration(seconds: 5));
    await _updateStatus('Scheduling for ${at.second}s from now...');
    final ok = await _notifications.showScheduled(
      id: 'scheduled-${DateTime.now().millisecondsSinceEpoch}',
      title: 'Scheduled',
      body: 'Fires at ${at.hour}:${at.minute}:${at.second}',
      scheduledAt: at.millisecondsSinceEpoch,
    );
    await _updateStatus(ok ? 'Scheduled' : 'Blocked (no permission)');
  }

  Future<void> _cancelAll() async {
    await _notifications.cancelAll();
    await _updateStatus('Cancelled all');
  }

  Future<void> _listPending() async {
    final pending = await _notifications.pending();
    await _updateStatus('Pending: ${pending.length} — ${pending.map((n) => n.id).join(", ")}');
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
