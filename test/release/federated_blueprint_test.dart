// Pins the v8 federated-plugin blueprint of this repository so a release
// cannot silently regress it: the workspace layout, the endorsement of every
// platform implementation, member lockstep, the kernel-only interface, the
// module lifecycle, and the hardened launch CI.
import 'dart:io';

import 'package:test/test.dart';

final String root = Directory.current.path;

String read(String relativePath) =>
    File('$root/$relativePath').readAsStringSync();

String versionOf(String relativePath) {
  final match = RegExp(
    r'^version:\s*(\S+)',
    multiLine: true,
  ).firstMatch(read(relativePath));
  expect(match, isNotNull, reason: '$relativePath declares no version');
  return match!.group(1)!;
}

const String appPackage = 'packages/zuraffa_notifications';
const List<String> members = [
  'zuraffa_notifications',
  'zuraffa_notifications_platform_interface',
  'zuraffa_notifications_android',
  'zuraffa_notifications_ios',
  'zuraffa_notifications_macos',
];

void main() {
  group('federated blueprint', () {
    test('the workspace lists the app-facing package and every member', () {
      final pubspec = read('pubspec.yaml');
      expect(pubspec, contains('name: zuraffa_notifications_workspace'));
      expect(pubspec, contains('publish_to: none'));
      for (final member in members) {
        expect(
          pubspec,
          contains('  - packages/$member'),
          reason: '$member must be a workspace member',
        );
        expect(
          File('$root/packages/$member/pubspec.yaml').existsSync(),
          isTrue,
          reason: '$member must live under packages/',
        );
      }
    });

    test('the app-facing package endorses every platform implementation', () {
      final pubspec = read('$appPackage/pubspec.yaml');
      expect(pubspec, contains('name: zuraffa_notifications'));
      for (final platform in ['android', 'ios', 'macos']) {
        expect(
          pubspec,
          contains('default_package: zuraffa_notifications_$platform'),
          reason: '$platform must be endorsed',
        );
      }
    });

    test('every workspace member is in version lockstep', () {
      final versions = {
        'workspace': versionOf('pubspec.yaml'),
        for (final member in members)
          member: versionOf('packages/$member/pubspec.yaml'),
      };
      expect(
        versions.values.toSet(),
        hasLength(1),
        reason: 'members drifted: $versions',
      );
    });

    test('every fleet dependency constraint matches the workspace version', () {
      // Issue #49: the mono-version bump moved the package versions to the
      // workspace train but left several fleet interdependency pins on an
      // older prerelease. A constraint that lags the train still resolves,
      // so nothing catches it until a consumer pins the newer one; pin the
      // declared constraints to the version the workspace itself declares.
      final workspaceVersion = versionOf('pubspec.yaml');
      final offenders = <String>[];
      for (final path in [
        'pubspec.yaml',
        for (final member in members) 'packages/$member/pubspec.yaml',
        // The example ships as an app entry point, not a published package,
        // but it is a consumer of the train all the same: a pin left behind
        // here silently drags the old prerelease back into its resolution.
        'example/pubspec.yaml',
      ]) {
        final lines = read(path).split('\n');
        for (var i = 0; i < lines.length; i++) {
          final match = RegExp(
            r'^\s+([a-z0-9_]+):\s*\^(8\.0\.0-dev\.\d+)',
          ).firstMatch(lines[i]);
          if (match == null) continue;
          final declared = '^${match.group(2)}';
          if (declared != '^$workspaceVersion') {
            offenders.add('$path:${i + 1} ${match.group(1)} $declared');
          }
        }
      }
      expect(
        offenders,
        isEmpty,
        reason:
            'fleet constraints must move with the workspace version '
            '($workspaceVersion): ${offenders.join(', ')}',
      );
    });

    test('the platform interface is kernel-only', () {
      final pubspec = read(
        'packages/zuraffa_notifications_platform_interface/pubspec.yaml',
      );
      expect(
        pubspec,
        contains('name: zuraffa_notifications_platform_interface'),
      );
      expect(pubspec, contains('zuraffa_core:'));
      expect(pubspec, isNot(contains('flutter:')));
      expect(pubspec, isNot(contains('plugin_platform_interface:')));

      final sources =
          Directory(
                '$root/packages/zuraffa_notifications_platform_interface/lib',
              )
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart'))
              .map((file) => file.readAsStringSync())
              .join('\n');
      expect(sources, contains('ZfaPlatformPort'));
      expect(
        sources,
        isNot(contains("import 'package:flutter/")),
        reason: 'the platform interface must stay zuraffa_core only',
      );
    });

    test('the module disposes the platform contract on stop', () {
      final module = read(
        '$appPackage/lib/src/module/notifications_module.dart',
      );
      expect(module, contains('Future<void> stop('));
      expect(module, contains('dispose('));
    });

    test('no published member commits dependency_overrides', () {
      // The workspace root and the example are publish_to: none and carry the
      // fleet's dev-only `xml` pin on purpose (scripts/update_fleet.sh writes
      // it; scripts/prepublish_compile_gate.sh strips it on publish). A
      // PUBLISHED member must never commit one: it silently overrides a
      // consumer's resolution and is not stripped for them.
      for (final member in members) {
        final path = 'packages/$member/pubspec.yaml';
        expect(
          RegExp(
            r'^dependency_overrides:',
            multiLine: true,
          ).hasMatch(read(path)),
          isFalse,
          reason: '$path commits dependency_overrides',
        );
      }
    });

    test('the launch CI is a SHA-pinned federated caller', () {
      final ci = read('.github/workflows/ci.yml');
      expect(ci, contains('permissions:'));
      expect(ci, contains('contents: read'));
      expect(
        ci,
        contains(
          'arrrrny/zuraffa_ci/.github/workflows/reusable-federated-plugin.yml@',
        ),
      );
      for (final match in RegExp(r'uses:\s*(\S+)').allMatches(ci)) {
        expect(
          match.group(1),
          matches(RegExp(r'@[0-9a-f]{40}$')),
          reason: 'every action and reusable workflow must be SHA-pinned',
        );
      }
    });

    test('the mutation gate is wired with a SHA-pinned diff caller', () {
      final mutation = read('.github/workflows/mutation.yml');
      expect(
        mutation,
        contains(
          'arrrrny/zuraffa_mutation_gate/.github/workflows/'
          'reusable-mutation.yml@',
        ),
      );
      expect(mutation, contains('mode: diff'));
      expect(
        mutation,
        matches(
          RegExp(
            r'arrrrny/zuraffa_mutation_gate/\.github/workflows/'
            r'reusable-mutation\.yml@[0-9a-f]{40}$',
            multiLine: true,
          ),
        ),
      );
    });

    test('the repo commits its local CI gate', () {
      final gate = File('$root/scripts/local_ci.sh');
      expect(gate.existsSync(), isTrue);
      expect(gate.statSync().modeString()[2], 'x');
    });
  });
}
