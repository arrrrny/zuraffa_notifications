// Regression tests for the pre-publish compile gate's pubspec injection
// (scripts/prepublish_compile_gate.sh) — issue #20: the injector appended
// every PAIR unconditionally, and the committed example/pubspec.yaml already
// carries the zuraffa_permissions sibling overrides, so the merged section
// listed those keys twice and the pub tooling died parsing the pubspec
// ("Error on line 38, column 3: Duplicate mapping key.") before any Swift
// compile — aborting the whole fleet publish run mid-resume.
//
// Like test_local_ci_script_test.dart, these tests exercise the committed
// script's OWN injection python (extracted from its heredoc, never a
// substitute copy) against a fixture tree laid out exactly as the fleet run
// did: the repo clone named zuraffa_notifications with the zuraffa_permissions
// checkout as its sibling. Everything stays network-free and build-free —
// the real `flutter build macos --release` is the operator's gate run, not a
// unit test.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

final String repoRoot = Directory.current.path;
final File gate = File('$repoRoot/scripts/prepublish_compile_gate.sh');
final File committedExamplePubspec = File('$repoRoot/example/pubspec.yaml');
final File committedRootPubspec = File('$repoRoot/pubspec.yaml');

/// The gate's PAIRS array, extracted verbatim from the committed script so
/// the fixture injects exactly what the gate injects.
List<(String, String)> extractPairs(String script) {
  final block = RegExp(
    r'PAIRS=\(\n([\s\S]*?)\n\)',
  ).firstMatch(script)?.group(1);
  if (block == null) {
    fail('scripts/prepublish_compile_gate.sh lost its PAIRS array');
  }
  return RegExp(
    r'"([^=]+)=([^"]+)"',
  ).allMatches(block).map((m) => (m.group(1)!, m.group(2)!)).toList();
}

/// The injection python, extracted verbatim from the committed script's
/// heredoc — never a substitute copy (see test_local_ci_script_test.dart).
String extractInjector(String script) {
  final match = RegExp(
    r"""python3 - "\$ROOT/example/pubspec\.yaml" "\$\{PAIRS\[@\]\}" <<'PY'\n([\s\S]*?)\nPY""",
  ).firstMatch(script);
  if (match == null) {
    fail(
      'scripts/prepublish_compile_gate.sh lost its injection python heredoc',
    );
  }
  return match.group(1)!;
}

/// A pubspec fixture tree laid out as the fleet publish run laid it out:
/// the repo clone (named zuraffa_notifications) whose example/ resolves the
/// gate's sibling PAIRS, and the zuraffa_permissions checkout one level up.
/// The committed example pubspec — the very file that crashed the fleet run —
/// is copied in verbatim, so the fixture reproduces the collision instead of
/// a hand-rolled lookalike.
Directory buildFleetFixture(Directory tmp) {
  final repoFixture = Directory('${tmp.path}/zuraffa_notifications');
  final exampleDir = Directory('${repoFixture.path}/example');
  exampleDir.createSync(recursive: true);
  committedRootPubspec.copySync('${repoFixture.path}/pubspec.yaml');
  committedExamplePubspec.copySync('${exampleDir.path}/pubspec.yaml');
  // the repo's own federated subpackages resolve through example/../<name>,
  // and every one the gate's PAIRS name must exist: the injector exits on a
  // missing sibling checkout, so a fixture that mirrors only some of them
  // tests a fleet layout the gate never runs against.
  for (final name in [
    'zuraffa_notifications',
    'zuraffa_notifications_android',
    'zuraffa_notifications_ios',
    'zuraffa_notifications_platform_interface',
    'zuraffa_notifications_macos',
  ]) {
    final dir = Directory('${repoFixture.path}/packages/$name');
    dir.createSync(recursive: true);
    File('${dir.path}/pubspec.yaml').writeAsStringSync('name: $name\n');
  }
  // the zuraffa_permissions checkout is a sibling of the repo clone, one
  // level above example/ — the exact shape the gate's PAIRS assume
  for (final name in [
    'zuraffa_permissions',
    'zuraffa_permissions_platform_interface',
    'zuraffa_permissions_macos',
  ]) {
    final dir = Directory('${tmp.path}/zuraffa_permissions/packages/$name');
    dir.createSync(recursive: true);
    File('${dir.path}/pubspec.yaml').writeAsStringSync('name: $name\n');
  }
  return exampleDir;
}

/// The `[header, end)` line range of the `dependency_overrides:` section, or
/// null when the pubspec carries no such section. Both readers below scan this
/// range — never the whole file — so a null-valued two-space key elsewhere in
/// the pubspec can never misdirect the lookup, and a section-final key with no
/// following line is out of bounds instead of a `RangeError`.
/// Mirrors the injector's own line-based scan: keys sit at exactly two-space
/// indent, sub-keys (`path:`) sit deeper and never match.
(int, int)? overrideSection(String pubspec) {
  final lines = pubspec.split('\n');
  final start = lines.indexWhere(
    (l) => RegExp(r'^dependency_overrides:\s*$').hasMatch(l),
  );
  if (start < 0) return null;
  var end = lines.length;
  for (var j = start + 1; j < lines.length; j++) {
    if (lines[j].trim().isNotEmpty && !RegExp(r'^[ \t#]').hasMatch(lines[j])) {
      end = j;
      break;
    }
  }
  return (start, end);
}

/// Top-level keys of the merged `dependency_overrides:` section, in order.
List<String> overrideKeys(String pubspec) {
  final section = overrideSection(pubspec);
  if (section == null) return [];
  final lines = pubspec.split('\n');
  final (start, end) = section;
  return lines
      .sublist(start + 1, end)
      .map((l) => RegExp(r'^  (\S[^:]*):').firstMatch(l)?.group(1))
      .whereType<String>()
      .toList();
}

/// The path value the section carries for [key], or null when the key is
/// absent or overridden inline (`xml: 7.1.0`).
///
/// The key is searched for INSIDE the section range only: a two-space
/// lookalike elsewhere in the pubspec (`dependencies:`, another section) must
/// never answer for this one, and a key on the section's last line has no
/// `path:` line after it within the section — an inline override, not a
/// missing value, and not a `RangeError`.
String? overridePath(String pubspec, String key) {
  final section = overrideSection(pubspec);
  if (section == null) return null;
  final lines = pubspec.split('\n');
  final (start, end) = section;
  final entry = RegExp('^  $key:\\s*\$');
  for (var i = start + 1; i < end; i++) {
    if (!entry.hasMatch(lines[i])) continue;
    if (i + 1 >= end) return null;
    return RegExp(r'^    path: (.+)$').firstMatch(lines[i + 1])?.group(1);
  }
  return null;
}

/// Whether a usable `python3` interpreter is on PATH. `Process.runSync` THROWS
/// `ProcessException` when the binary is missing — it only reports a missing
/// interpreter through a non-zero exit code when python3 exists but failed, so
/// an uncaught call would crash the suite instead of skipping it.
bool python3Usable() {
  try {
    return Process.runSync('python3', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

void main() {
  final committedScript = gate.readAsStringSync();
  final pairs = extractPairs(committedScript);
  final injector = extractInjector(committedScript);

  // `python3` is not a declared dependency of the unit suite: a missing
  // interpreter is a SKIP, not a crash. A visible skip inside a test body —
  // not a bare `return` from main(), which registers zero tests and reads
  // green — is the same contract as test_local_ci_script_test.dart.
  if (!python3Usable()) {
    test('python3 is not available on this host', () {
      markTestSkipped('python3 is not available on this host');
    });
    return;
  }

  Future<ProcessResult> runInjector(Directory exampleDir, Directory tmp) {
    final script = File('${tmp.path}/inject.py');
    script.writeAsStringSync(injector);
    return Process.run(
      'python3',
      [
        script.path,
        '${exampleDir.path}/pubspec.yaml',
        ...pairs.map(((String, String) p) => '${p.$1}=${p.$2}'),
      ],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
  }

  test('the committed gate exists and carries the executable bit', () {
    if (!gate.existsSync()) fail('scripts/prepublish_compile_gate.sh missing');
    final modeString = gate.statSync().modeString();
    expect(
      modeString[2],
      'x',
      reason:
          'publish_fleet.sh invokes the gate as a script; '
          'mode is $modeString',
    );
  });

  test('injection never duplicates an override the example pubspec already '
      'carries (issue #20)', () async {
    final tmp = Directory.systemTemp.createTempSync('issue20');
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
    final exampleDir = buildFleetFixture(tmp);

    // The committed example carries no dependency_overrides (the manifest
    // gate rejects a committed non-fleet override), so seed the section this
    // regression exercises: the injector must keep an existing entry instead
    // of re-appending it.
    const seededXmlPin = '7.2.0';
    final fixturePubspec = File('${exampleDir.path}/pubspec.yaml');
    fixturePubspec.writeAsStringSync(
      '${fixturePubspec.readAsStringSync()}\n'
      'dependency_overrides:\n'
      '  xml: $seededXmlPin\n',
    );

    final result = await runInjector(exampleDir, tmp);
    expect(result.exitCode, 0, reason: 'injection failed:\n${result.stderr}');

    final merged = File('${exampleDir.path}/pubspec.yaml').readAsStringSync();

    // THE regression: the committed section already overrides the three
    // zuraffa_permissions siblings, and the gate's PAIRS name the same
    // three — re-appending them emitted a duplicate mapping key and the
    // pub tooling crashed parsing the pubspec before any Swift compiled
    // (issue #20: "Error on line 38, column 3: Duplicate mapping key.").
    final keys = overrideKeys(merged);
    final counts = <String, int>{};
    for (final key in keys) {
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final dupes = counts.entries
        .where((e) => e.value > 1)
        .map((e) => '${e.key} x${e.value}')
        .toList();
    expect(
      dupes,
      isEmpty,
      reason:
          'the merged dependency_overrides section carries duplicate '
          'mapping keys — the pub tooling dies parsing the pubspec '
          'before any Swift compiles (issue #20)\n\n$merged',
    );

    // the committed entries survive exactly once, with their committed
    // values — the injector keeps the section's own overrides
    expect(
      overridePath(merged, 'zuraffa_permissions'),
      '../../zuraffa_permissions/packages/zuraffa_permissions',
    );
    expect(
      overridePath(merged, 'zuraffa_permissions_platform_interface'),
      '../../zuraffa_permissions/packages/zuraffa_permissions_platform_interface',
    );
    expect(
      overridePath(merged, 'zuraffa_permissions_macos'),
      '../../zuraffa_permissions/packages/zuraffa_permissions_macos',
    );
    // The seeded xml pin is a kept entry, not a transient pair.
    expect(
      merged,
      contains('  xml: $seededXmlPin'),
      reason: 'the seeded xml pin is a kept entry, not a transient pair',
    );

    // and the siblings the committed section does NOT carry are still
    // injected — the gate must not over-dedupe itself into a no-op
    expect(
      overridePath(merged, 'zuraffa_notifications'),
      '../packages/zuraffa_notifications',
    );
    expect(
      overridePath(merged, 'zuraffa_notifications_platform_interface'),
      '../packages/zuraffa_notifications_platform_interface',
    );
    expect(
      overridePath(merged, 'zuraffa_notifications_macos'),
      '../packages/zuraffa_notifications_macos',
    );
  });

  test(
    'a pubspec without a dependency_overrides section gets every pair',
    () async {
      final tmp = Directory.systemTemp.createTempSync('issue20-empty');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final exampleDir = buildFleetFixture(tmp);
      // strip any committed section: the injector must append it itself
      final lines = File(
        '${exampleDir.path}/pubspec.yaml',
      ).readAsStringSync().split('\n');
      final sectionStart = lines.indexWhere(
        (l) => RegExp(r'^dependency_overrides:\s*$').hasMatch(l),
      );
      final bare = (sectionStart < 0 ? lines : lines.take(sectionStart)).join(
        '\n',
      );
      File('${exampleDir.path}/pubspec.yaml').writeAsStringSync(bare);

      final result = await runInjector(exampleDir, tmp);
      expect(result.exitCode, 0, reason: 'injection failed:\n${result.stderr}');

      final merged = File('${exampleDir.path}/pubspec.yaml').readAsStringSync();
      expect(
        overrideKeys(merged),
        unorderedEquals(pairs.map((p) => p.$1)),
        reason: 'every PAIR must land when nothing pre-exists\n\n$merged',
      );
    },
  );

  test(
    're-running the injection is idempotent (fleet resume reruns it)',
    () async {
      final tmp = Directory.systemTemp.createTempSync('issue20-rerun');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final exampleDir = buildFleetFixture(tmp);

      await runInjector(exampleDir, tmp);
      final once = File('${exampleDir.path}/pubspec.yaml').readAsStringSync();
      await runInjector(exampleDir, tmp);
      final twice = File('${exampleDir.path}/pubspec.yaml').readAsStringSync();

      expect(
        overrideKeys(twice),
        overrideKeys(once),
        reason:
            'publish_fleet.sh resume reruns the gate; the second injection '
            'must not re-append the pairs it injected the first time',
      );
    },
  );

  // The two readers above are the tests' own instruments: a wrong path value
  // or a crash in them reads as a failed assertion on the injector, so they
  // are pinned against the exact shapes that used to misdirect them.
  group('overridePath', () {
    test('reads a path from the dependency_overrides section only', () {
      const pubspec = '''
name: fixture
dependencies:
  zuraffa_permissions: ^7.4.2
dependency_overrides:
  xml: 7.1.0
  zuraffa_permissions:
    path: ../../zuraffa_permissions/packages/zuraffa_permissions
flutter:
  uses-material-design: true
''';
      expect(
        overridePath(pubspec, 'zuraffa_permissions'),
        '../../zuraffa_permissions/packages/zuraffa_permissions',
        reason:
            'the two-space key in `dependencies:` must not answer for the '
            'override section — the scan is confined to the section range',
      );
      expect(
        overridePath(pubspec, 'xml'),
        isNull,
        reason: 'an inline override carries no `path:` line',
      );
      expect(overridePath(pubspec, 'absent'), isNull);
    });

    test(
      'a key on the section\'s last line does not read past the section',
      () {
        const pubspec = '''
name: fixture
dependency_overrides:
  xml: 7.1.0
  zuraffa_permissions:
flutter:
  uses-material-design: true
''';
        expect(
          () => overridePath(pubspec, 'zuraffa_permissions'),
          returnsNormally,
          reason:
              'the section-final key has no following line inside the section',
        );
        expect(overridePath(pubspec, 'zuraffa_permissions'), isNull);
      },
    );

    test('a pubspec with no dependency_overrides section reads as nothing', () {
      expect(overrideKeys('name: fixture\n'), isEmpty);
      expect(overridePath('name: fixture\n', 'anything'), isNull);
    });
  });
}
