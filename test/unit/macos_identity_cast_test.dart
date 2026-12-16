// Regression tests for the macOS identity-cast fix (issue #26): hosted
// 7.4.1/7.4.2 parsed the method-channel arguments as [String: Any?] and
// extracted the identity fields by string interpolation, so every identity
// string rendered as Optional(<value>). The per-notification action
// category was hit twice — content.categoryIdentifier carried
// __zuraffa_actions_Optional(<id>) while registerCategory re-wrapped its
// own lookup to Optional(__zuraffa_actions_Optional(<id>)) —
// UNUserNotificationCenter never matched the registered category, so
// action buttons and text-input quick replies silently never rendered on
// macOS (notify.human answered delivered: true; the human saw a bare
// notification).
//
// The fix (46d8b2d) casts the arguments to [String: Any] and extracts
// every identity field with `as? String ?? ""` — never interpolation.
// The Swift source is not unit-testable from Dart, so like
// test_local_ci_script_test.dart these tests exercise the COMMITTED
// source as text, pinning the exact patterns the fix mandates and
// banning the interpolation pattern that poisoned the identity strings.
import 'dart:io';

import 'package:test/test.dart';

final String repoRoot = Directory.current.path;
final File macosPlugin = File(
  '$repoRoot/packages/zuraffa_notifications_macos/macos/'
  'zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/'
  'SwiftZuraffaNotificationsPlugin.swift',
);

void main() {
  late String source;

  setUpAll(() {
    expect(
      macosPlugin.existsSync(),
      isTrue,
      reason: 'the macOS plugin source moved — repoint the regression test',
    );
    source = macosPlugin.readAsStringSync();
  });

  group('method-channel arguments cast (issue #26)', () {
    test('arguments never cast to [String: Any?]', () {
      expect(
        source,
        isNot(contains('as? [String: Any?]')),
        reason:
            'a [String: Any?] cast gives every lookup the dictionary value '
            'type Optional — the exact Optional-wrap the identity-cast fix '
            'removed. Cast to [String: Any] instead.',
      );
    });

    test('arguments cast to [String: Any] at both entry points', () {
      expect(
        'guard let map = call.arguments as? [String: Any] else {'.allMatches(
          source,
        ),
        hasLength(2),
        reason:
            'showNotification and registerChannel each decode call.arguments '
            '— both must use the non-Optional-valued cast',
      );
    });
  });

  group('identity fields are cast, never interpolated (issue #26)', () {
    test('no map lookup travels through string interpolation', () {
      expect(
        source,
        isNot(contains('"\\(map[')),
        reason:
            'interpolating a lookup out of an Optional-valued map bakes '
            'Optional(<value>) into the identity string',
      );
      expect(
        source,
        isNot(contains('"\\(action[')),
        reason:
            'same poison for per-action ids and titles inside '
            'registerCategory',
      );
    });

    test('showNotification casts id/title/body out of the map', () {
      for (final field in ['id', 'title', 'body']) {
        expect(
          source,
          contains('let $field = map["$field"] as? String ?? ""'),
          reason:
              '$field rides the content identity — cast it, never '
              'interpolate',
        );
      }
    });

    test('registerCategory casts the category id out of the map', () {
      expect(
        source,
        contains('let id = map["id"] as? String ?? ""'),
        reason:
            'registerCategory owns the registered category identifier; the '
            'content side builds __zuraffa_actions_<id> from the cast id, so '
            'both must come from the same cast or the match silently fails',
      );
    });

    test('per-action id and title are cast; title falls back to actionId', () {
      expect(source, contains('let actionId = action["id"] as? String ?? ""'));
      expect(
        source,
        contains('let title = action["title"] as? String ?? actionId'),
        reason:
            'the interpolation-era fallback action["title"] ?? action["id"] '
            'double-wrapped the fallback; the cast form falls back to the '
            'already-cast actionId',
      );
    });
  });

  group('action wire parsing (issue #26)', () {
    test('parseActions yields [String: Any] action maps', () {
      expect(
        source,
        contains('-> [[String: Any]]'),
        reason:
            'parseActions feeds registerCategory; Optional-valued elements '
            're-introduce the interpolation hazard downstream',
      );
      expect(source, contains(r'list.compactMap { $0 as? [String: Any] }'));
    });

    test('registerCategory takes non-Optional-valued maps', () {
      expect(source, contains('_ map: [String: Any],'));
      expect(source, contains('actions: [[String: Any]] = [],'));
    });
  });
}
