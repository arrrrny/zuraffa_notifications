import 'dart:convert';

import 'package:http/http.dart' as http;

/// What kind of engagement happened.
enum NotificationEngagementAction {
  /// The user tapped the notification (the app navigates to the
  /// deeplink).
  opened,

  /// The user read the entry from the profile tab without a tap.
  read,

  /// The user cleared every unread entry at once.
  readAll;

  /// The wire value sent to the backend.
  String get wire => switch (this) {
    opened => 'opened',
    read => 'read',
    readAll => 'read_all',
  };
}

/// One engagement event on the way back to the backend.
class NotificationEngagementEvent {
  /// The notification the user engaged with.
  final String notificationId;

  /// The deeplink that came with the notification (null when none).
  final String? deeplink;

  /// What the user did.
  final NotificationEngagementAction action;

  /// Epoch-ms of the engagement.
  final int timestamp;

  /// App-defined payload echoed back with the event.
  final Map<String, Object?> payload;

  const NotificationEngagementEvent({
    required this.notificationId,
    this.deeplink,
    required this.action,
    required this.timestamp,
    this.payload = const {},
  });

  /// The GraphQL input map the default reporter sends.
  Map<String, Object?> toInput() => {
    'notificationId': notificationId,
    if (deeplink != null) 'deeplink': deeplink,
    'action': action.wire,
    'timestamp': timestamp,
    if (payload.isNotEmpty) 'payload': payload,
  };
}

/// The engagement seam: report [NotificationEngagementEvent]s to
/// whatever backend owns the notification lifecycle.
abstract class NotificationEngagementReporter {
  /// Reports [event]; returns whether the backend accepted it.
  Future<bool> report(NotificationEngagementEvent event);
}

/// Reports engagement events to a Vendure backend as GraphQL mutations.
///
/// Vendure schemas are project-specific, so the mutation document is
/// configurable — the default matches the `trackNotificationEngagement`
/// custom mutation; override [document] to name your own.
class VendureEngagementReporter implements NotificationEngagementReporter {
  /// The GraphQL mutation document (must expose an `$input` variable).
  final String document;

  /// The variable name the input map is bound to.
  final String inputVariable;

  /// The Vendure endpoint (e.g. `https://shop.example.com/shop-api`).
  final Uri endpoint;

  /// Extra headers (auth, tenant, …).
  final Map<String, String> headers;

  final http.Client _client;

  /// The default mutation document.
  static const defaultDocument =
      'mutation TrackNotificationEngagement(\$input: NotificationEngagementInput!) {\n'
      '  trackNotificationEngagement(input: \$input) {\n'
      '    id\n'
      '  }\n'
      '}';

  VendureEngagementReporter({
    required http.Client client,
    required this.endpoint,
    this.headers = const {},
    this.document = defaultDocument,
    this.inputVariable = 'input',
  }) : _client = client;

  @override
  Future<bool> report(NotificationEngagementEvent event) async {
    try {
      final response = await _client.post(
        endpoint,
        headers: {'content-type': 'application/json', ...headers},
        body: jsonEncode({
          'query': document,
          'variables': {inputVariable: event.toInput()},
        }),
      );
      if (response.statusCode != 200) return false;
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, Object?> && !decoded.containsKey('errors');
    } catch (_) {
      return false;
    }
  }
}

/// A reporter that only records what it is given (tests and dry runs).
class RecordingEngagementReporter implements NotificationEngagementReporter {
  /// Every event reported, in order.
  final List<NotificationEngagementEvent> events = [];

  @override
  Future<bool> report(NotificationEngagementEvent event) async {
    events.add(event);
    return true;
  }
}

/// Wraps a reporter so a backend failure never breaks the caller: the
/// tap still navigates, the read state still lands, and the failure is
/// counted on [failures].
class FaultTolerantEngagementReporter
    implements NotificationEngagementReporter {
  final NotificationEngagementReporter _inner;

  /// How many reports failed so far.
  int failures = 0;

  /// Called with every failing event (observability hook).
  void Function(NotificationEngagementEvent event, Object error)? onError;

  FaultTolerantEngagementReporter(this._inner);

  @override
  Future<bool> report(NotificationEngagementEvent event) async {
    try {
      final sent = await _inner.report(event);
      if (!sent) failures++;
      return sent;
    } catch (error) {
      failures++;
      onError?.call(event, error);
      return false;
    }
  }
}

/// A reporter backed by a fresh [http.Client] for one-shot use.
NotificationEngagementReporter vendureEngagementReporter({
  required Uri endpoint,
  Map<String, String> headers = const {},
  String document = VendureEngagementReporter.defaultDocument,
}) {
  return VendureEngagementReporter(
    client: http.Client(),
    endpoint: endpoint,
    headers: headers,
    document: document,
  );
}
