// Regression tests for issue #47: the iOS implementation shipped only a
// CocoaPods podspec, so Flutter's default Swift-Package-Manager integration
// could not build the module its generated registrant imports
// (`Module 'zuraffa_notifications_ios' not found`), and the Swift source
// carried three Xcode 26.3 compile errors (a private channel read from the
// tap delegate, the nonexistent UNTextInputNotificationActionResponse, and
// an optional delegate method called without optional chaining).
//
// The Swift source is not unit-testable from Dart, so like
// macos_identity_cast_test.dart these tests exercise the COMMITTED source as
// text and pin the package layout Flutter's tool resolves.
import 'dart:io';

import 'package:test/test.dart';

final String repoRoot = Directory.current.path;

String read(String relativePath) =>
    File('$repoRoot/$relativePath').readAsStringSync();

bool exists(String relativePath) =>
    File('$repoRoot/$relativePath').existsSync();

const String iosPackage = 'packages/zuraffa_notifications_ios';
const String spmManifestPath =
    '$iosPackage/ios/zuraffa_notifications_ios/Package.swift';
const String swiftSourcePath =
    '$iosPackage/ios/zuraffa_notifications_ios/Sources/'
    'zuraffa_notifications_ios/SwiftZuraffaNotificationsPlugin.swift';

void main() {
  group('iOS SPM manifest (issue #47)', () {
    // Flutter resolves a plugin's Swift package at
    // <package>/<platform>/<package name>/Package.swift and its podspec at
    // <package>/<platform>/<package name>.podspec (plugins.dart
    // pluginSwiftPackageManifestPath / pluginPodspecPath).
    test('the manifest lives where Flutter resolves it', () {
      expect(
        exists(spmManifestPath),
        isTrue,
        reason:
            'Flutter looks for the iOS Swift package at $spmManifestPath; '
            'without it the registrant imports a module that cannot build',
      );
    });

    test('the manifest declares the module the registrant imports', () {
      final manifest = read(spmManifestPath);
      expect(manifest, contains('name: "zuraffa_notifications_ios"'));
      expect(manifest, contains('.iOS("13.0")'));
      expect(
        manifest,
        contains(
          '.library(name: "zuraffa-notifications-ios", '
          'targets: ["zuraffa_notifications_ios"])',
        ),
        reason:
            'Flutter depends on the product named after the plugin with '
            'underscores replaced by hyphens',
      );
      expect(
        manifest,
        contains(
          '.package(name: "FlutterFramework", path: "../FlutterFramework")',
        ),
      );
      expect(
        manifest,
        contains(
          '.product(name: "FlutterFramework", package: "FlutterFramework")',
        ),
      );
    });

    test('the Swift source lives in the SPM target and the podspec follows', () {
      expect(
        exists(swiftSourcePath),
        isTrue,
        reason: 'the SPM target compiles its Sources/ directory',
      );
      expect(
        exists('$iosPackage/ios/Classes/SwiftZuraffaNotificationsPlugin.swift'),
        isFalse,
        reason: 'the CocoaPods-only Classes/ layout was moved into the target',
      );
      final podspec = read('$iosPackage/ios/zuraffa_notifications_ios.podspec');
      expect(
        podspec,
        contains("s.name             = 'zuraffa_notifications_ios'"),
      );
      expect(
        podspec,
        contains(
          "s.source_files     = "
          "'zuraffa_notifications_ios/Sources/zuraffa_notifications_ios/**/*'",
        ),
        reason: 'the podspec must compile the same sources as the SPM target',
      );
    });
  });

  group('iOS Swift compile errors (issue #47)', () {
    late String source;

    setUpAll(() {
      expect(
        exists(swiftSourcePath),
        isTrue,
        reason: 'the iOS plugin source moved — repoint the regression test',
      );
      source = read(swiftSourcePath);
    });

    test('the text-input response uses the real UserNotifications type', () {
      expect(
        source,
        isNot(contains('UNTextInputNotificationActionResponse')),
        reason:
            'no such type exists — the UserNotifications name is '
            'UNTextInputNotificationResponse',
      );
      expect(source, contains('as? UNTextInputNotificationResponse'));
    });

    test('the channel is reachable from the tap delegate', () {
      expect(
        RegExp(
          r'^  private static var channel',
          multiLine: true,
        ).hasMatch(source),
        isFalse,
        reason:
            'NotificationTapDelegate reads the channel, so a private member '
            'fails with "inaccessible due to private protection level"',
      );
      expect(source, contains('fileprivate static var channel'));
    });

    test('the optional delegate methods are called with optional chaining', () {
      expect(
        source,
        isNot(contains('previous.userNotificationCenter(')),
        reason:
            'UNUserNotificationCenterDelegate methods are @objc optional; '
            'calling one without `?` does not compile',
      );
      expect(
        'previous.userNotificationCenter?('.allMatches(source),
        hasLength(2),
        reason: 'both the willPresent and didReceive proxies forward',
      );
    });

    test('the proxy falls back to the local completion handler', () {
      expect(
        source,
        contains('let handled: Void? = previous.userNotificationCenter?('),
        reason:
            'willPresent must capture whether the proxy handled the call: '
            'optional chaining yields nil when the previous delegate does '
            'not implement the @objc optional method, and returning anyway '
            'drops the completion handler',
      );
      expect(
        source,
        contains('if handled != nil { return }'),
        reason: 'willPresent presents itself when the proxy did not handle',
      );
      expect(
        source,
        contains(
          'center, didReceive: response, withCompletionHandler: '
          'completionHandler\n      ) != nil',
        ),
        reason:
            'didReceive must only skip the local completion handler when the '
            'proxy handled the response',
      );
    });
  });
}
