// Regression tests for the api golden gate wrapper (scripts/api_check.sh) —
// issue #51: `dart run api_summary --check` was killed by a 240s step cap on a
// loaded host (exit 124), which says nothing about whether the golden is
// right. The wrapper owns a budget that cannot regress below 600s and prints
// progress while a member is analyzed.
//
// Like test_local_ci_script_test.dart, these tests run the COMMITTED script
// (copied byte-identical into a fixture tree) with a fake `dart` on PATH:
// no network, no analysis, no real golden.
import 'dart:io';

import 'package:test/test.dart';

final String repoRoot = Directory.current.path;
final File script = File('$repoRoot/scripts/api_check.sh');

late Directory fixture;
late Directory fakeBin;
late File dartLog;

void writeExecutable(File file, String contents) {
  file.writeAsStringSync(contents);
  final chmod = Process.runSync('chmod', ['+x', file.path]);
  expect(chmod.exitCode, 0, reason: 'chmod failed: ${chmod.stderr}');
}

/// Stands in for the real `dart`: records its arguments, fails for a member
/// whose name carries `fail`, and sleeps for [FAKE_DART_SLEEP] seconds.
const String fakeDart = r'''
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_DART_LOG"
member=""
for arg in "$@"; do
  case "$arg" in packages/*) member="$arg";; esac
done
case "$member" in
  *fail*) echo "fake api_summary: golden mismatch in $member" >&2; exit 1;;
esac
sleep "${FAKE_DART_SLEEP:-0}"
exit 0
''';

void main() {
  setUp(() {
    fixture = Directory.systemTemp.createTempSync('api_check_51_');
    Directory('${fixture.path}/scripts').createSync();
    script.copySync('${fixture.path}/scripts/api_check.sh');
    fakeBin = Directory('${fixture.path}/fakebin')..createSync();
    dartLog = File('${fixture.path}/dart.log')..writeAsStringSync('');
    writeExecutable(File('${fakeBin.path}/dart'), fakeDart);
    for (final member in ['zuraffa_notifications', 'platform_interface']) {
      Directory('${fixture.path}/packages/$member').createSync(recursive: true);
      File(
        '${fixture.path}/packages/$member/api.txt',
      ).writeAsStringSync('golden\n');
    }
    // a member with no golden: never checked
    Directory('${fixture.path}/packages/no_golden').createSync(recursive: true);
  });

  tearDown(() => fixture.deleteSync(recursive: true));

  ProcessResult run(List<String> args, {Map<String, String> env = const {}}) {
    return Process.runSync(
      'bash',
      ['${fixture.path}/scripts/api_check.sh', ...args],
      workingDirectory: fixture.path,
      environment: {
        'PATH': '${fakeBin.path}:${Platform.environment['PATH'] ?? ''}',
        'FAKE_DART_LOG': dartLog.path,
        ...env,
      },
    );
  }

  test('the committed api_check gate exists, is executable and parses', () {
    expect(
      script.existsSync(),
      isTrue,
      reason: 'scripts/api_check.sh is the api golden gate',
    );
    expect(
      Process.runSync('test', ['-x', script.path]).exitCode,
      0,
      reason: 'the gate must be executable',
    );
    final syntax = Process.runSync('bash', ['-n', script.path]);
    expect(syntax.exitCode, 0, reason: '${syntax.stderr}');
  });

  test('a budget below the 600s floor is refused before anything runs', () {
    final result = run(const [], env: {'API_CHECK_TIMEOUT': '240'});
    expect(result.exitCode, 2);
    expect('${result.stderr}', contains('600'));
    expect('${result.stderr}', contains('#51'));
    expect(dartLog.readAsStringSync(), isEmpty);
  });

  test('checks every member that commits an api.txt, and only those', () {
    final result = run(const []);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final calls = dartLog.readAsLinesSync();
    expect(calls, hasLength(2));
    expect(calls[0], contains('-p packages/platform_interface'));
    expect(calls[1], contains('-p packages/zuraffa_notifications'));
    expect(calls.join('\n'), isNot(contains('no_golden')));
    expect('${result.stdout}', contains('platform_interface OK'));
    expect('${result.stdout}', contains('zuraffa_notifications OK'));
  });

  test('an explicit member argument narrows the run', () {
    final result = run(['packages/zuraffa_notifications']);
    expect(result.exitCode, 0);
    final calls = dartLog.readAsLinesSync();
    expect(calls, hasLength(1));
    expect(calls.single, contains('-p packages/zuraffa_notifications'));
  });

  test('a failing golden fails the gate and stops at the first failure', () {
    Directory('${fixture.path}/packages/fail_member').createSync();
    File(
      '${fixture.path}/packages/fail_member/api.txt',
    ).writeAsStringSync('golden\n');
    final result = run(const []);
    expect(result.exitCode, 1);
    expect(
      dartLog.readAsLinesSync(),
      hasLength(1),
      reason: 'fail-fast, like the inline loop it replaces',
    );
    expect('${result.stderr}', contains('FAILED'));
  });

  test('a slow check reports progress instead of silence', () {
    final result = run(
      ['packages/zuraffa_notifications'],
      env: {'FAKE_DART_SLEEP': '3', 'API_CHECK_HEARTBEAT': '1'},
    );
    expect(result.exitCode, 0);
    expect('${result.stderr}', contains('still running'));
  });

  test('a zero-padded budget is read as decimal, never octal', () {
    // A budget below the floor is still refused when zero-padded ...
    for (final padded in ['08', '0600']) {
      final result = run(
        ['packages/zuraffa_notifications'],
        env: {'API_CHECK_TIMEOUT': padded},
      );
      if (padded == '08') {
        expect(result.exitCode, 2, reason: '08 is 8s, below the 600s floor');
        expect('${result.stderr}', contains('refusing a budget'));
        expect(dartLog.readAsStringSync(), isEmpty);
      } else {
        // ... and 0600 is 600s, not octal 384.
        expect(result.exitCode, 0, reason: '${result.stderr}');
        expect(dartLog.readAsLinesSync(), hasLength(1));
      }
    }
  });

  test('a timed-out check is reported as TIMED OUT and propagates 124', () {
    writeExecutable(File('${fakeBin.path}/timeout'), r'''
#!/usr/bin/env bash
exit 124
''');
    final result = run(['packages/zuraffa_notifications']);
    expect(result.exitCode, 124);
    expect('${result.stderr}', contains('TIMED OUT'));
  });

  test('the >= 600s budget is handed to the timeout supervisor', () {
    final timeoutLog = File('${fixture.path}/timeout.log')
      ..writeAsStringSync('');
    writeExecutable(File('${fakeBin.path}/timeout'), r'''
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_TIMEOUT_LOG"
exit 0
''');
    final result = run(
      ['packages/zuraffa_notifications'],
      env: {'FAKE_TIMEOUT_LOG': timeoutLog.path},
    );
    expect(result.exitCode, 0);
    final line = timeoutLog.readAsStringSync();
    expect(line, contains('600'));
    expect(line, contains('dart run api_summary'));
  });
}
