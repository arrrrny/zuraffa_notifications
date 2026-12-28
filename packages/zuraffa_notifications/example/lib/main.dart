import 'dart:async';

// Flutter 3.50 deprecates material.dart in favour of material_ui; keep the
// standard Material widgets until the ecosystem completes that migration.
// ignore: deprecated_member_use -- Standard Material UI used for pub.dev demo.
import 'package:flutter/material.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Endorsed federated plugin: install the Flutter MethodChannel messenger
  // before any channel call, then listen for native tap callbacks.
  installNotificationMessenger();
  unawaited(ZuraffaNotificationsPlatform.instance.listenForTaps());
  runApp(const NotificationsExampleApp());
}

/// Interactive offline demo showcasing permission-gated local notifications,
/// the persistent profile-tab inbox, action quick-replies, and engagement
/// reporting without requiring native platform setup or external backends.
class NotificationsExampleApp extends StatelessWidget {
  const NotificationsExampleApp({
    super.key,
    this.module,
    this.permissionAdapter,
    this.port,
    this.engagement,
  });

  final NotificationsModule? module;
  final InMemoryPermissionAdapter? permissionAdapter;
  final InMemoryNotificationAdapter? port;
  final RecordingEngagementReporter? engagement;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zuraffa Notifications Example',
    theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
    home: NotificationsHomePage(
      module: module,
      permissionAdapter: permissionAdapter,
      port: port,
      engagement: engagement,
    ),
  );
}

class NotificationsHomePage extends StatefulWidget {
  const NotificationsHomePage({
    super.key,
    this.module,
    this.permissionAdapter,
    this.port,
    this.engagement,
  });

  final NotificationsModule? module;
  final InMemoryPermissionAdapter? permissionAdapter;
  final InMemoryNotificationAdapter? port;
  final RecordingEngagementReporter? engagement;

  @override
  State<NotificationsHomePage> createState() => _NotificationsHomePageState();
}

class _NotificationsHomePageState extends State<NotificationsHomePage> {
  final ZfaContext _context = ZfaContext.root();
  late final InMemoryPermissionAdapter _permissionAdapter;
  late final InMemoryNotificationAdapter _port;
  late final RecordingEngagementReporter _engagement;
  late final NotificationsModule _module;
  late final bool _ownsModule;

  InboxListFilter _filter = InboxListFilter.all;
  List<InboxNotification> _entries = const <InboxNotification>[];
  String _status = 'Ready (offline in-memory mode)';
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    _permissionAdapter =
        widget.permissionAdapter ??
        (InMemoryPermissionAdapter()
          ..setPromptOutcome('notifications', PermissionStatus.granted));
    _port = widget.port ?? InMemoryNotificationAdapter();
    _engagement = widget.engagement ?? RecordingEngagementReporter();
    _ownsModule = widget.module == null;
    _module =
        widget.module ??
        NotificationsModule(
          port: _port,
          permissions: PermissionService(port: _permissionAdapter),
          engagement: _engagement,
        );
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    await _module.start(_context);
    await _refresh();
  }

  @override
  void dispose() {
    if (_ownsModule) {
      unawaited(_module.stop());
    }
    super.dispose();
  }

  Future<void> _refresh([String? status]) async {
    final result = await _module.inbox.list(filter: _filter, context: _context);
    if (!mounted) return;
    setState(() {
      _entries = result.valueOrNull ?? const <InboxNotification>[];
      if (status != null) _status = status;
    });
  }

  Future<void> _sendNow() async {
    _counter++;
    final id = 'demo-$_counter';
    final result = await _module.service.showNow(
      id: id,
      title: 'Order update #$_counter',
      body: 'Delivered offline to the in-memory inbox.',
      deeplink: 'app://orders/$_counter',
      actions: const <NotificationAction>[
        NotificationAction(id: 'ack', title: 'Ack', opensApp: false),
        NotificationAction(
          id: 'reply',
          title: 'Reply',
          textInput: true,
          placeholder: 'Send a note',
        ),
      ],
      context: _context,
    );
    await _refresh(
      result.isOk ? 'Sent $id' : 'Blocked: ${result.errorOrNull?.code}',
    );
  }

  Future<void> _schedule() async {
    _counter++;
    final id = 'sched-$_counter';
    final scheduledAt = DateTime.now().millisecondsSinceEpoch + 5000;
    final result = await _module.service.showScheduled(
      id: id,
      title: 'Scheduled #$_counter',
      body: 'Waiting for deliverDue tick.',
      scheduledAt: scheduledAt,
      deeplink: 'app://reminders/$_counter',
      context: _context,
    );
    await _refresh(
      result.isOk ? 'Scheduled $id' : 'Blocked: ${result.errorOrNull?.code}',
    );
  }

  Future<void> _tapEntry(InboxNotification entry) async {
    final result = await _module.service.handleTap(
      NotificationInteraction(
        notificationId: entry.id,
        actionId: 'default',
        deeplink: entry.deeplink,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
      _context,
    );
    await _refresh('Opened -> ${result.valueOrNull ?? '(no deeplink)'}');
  }

  Future<void> _toggleFilter() async {
    setState(() {
      _filter = _filter == InboxListFilter.all
          ? InboxListFilter.unread
          : InboxListFilter.all;
    });
    await _refresh('Filter: ${_filter.name}');
  }

  Future<void> _markAllRead() async {
    final result = await _module.inbox.markAllRead(_context);
    await _refresh('Marked ${result.valueOrNull ?? 0} read');
  }

  Future<void> _deleteAll() async {
    final result = await _module.inbox.deleteAll(_context);
    await _refresh('Deleted ${result.valueOrNull ?? 0} entries');
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _entries.where((e) => e.readAt == null).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Zuraffa Notifications'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text('Badge: ${_port.badgeCount} | Unread: $unreadCount'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(_status, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('Engagement events recorded: ${_engagement.events.length}'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ElevatedButton(
                  onPressed: _sendNow,
                  child: const Text('Send Now'),
                ),
                ElevatedButton(
                  onPressed: _schedule,
                  child: const Text('Schedule'),
                ),
                ElevatedButton(
                  onPressed: _toggleFilter,
                  child: Text('Filter: ${_filter.name}'),
                ),
                ElevatedButton(
                  onPressed: _markAllRead,
                  child: const Text('Mark All Read'),
                ),
                ElevatedButton(
                  onPressed: _deleteAll,
                  child: const Text('Clear Inbox'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _entries.isEmpty
                  ? const Center(child: Text('Inbox is empty'))
                  : ListView.builder(
                      itemCount: _entries.length,
                      itemBuilder: (context, index) {
                        final entry = _entries[index];
                        return ListTile(
                          title: Text(entry.title),
                          subtitle: Text(entry.body),
                          trailing: Text(
                            entry.readAt == null ? 'UNREAD' : 'READ',
                          ),
                          onTap: () => _tapEntry(entry),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
