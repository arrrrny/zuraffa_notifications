// Repo-hygiene tests for the local CI gate (scripts/local_ci.sh), mirroring
// the canonical harness pattern from arrrrny/forklift
// (test/unit/test_local_ci_script_test.dart): static pins on the committed
// gate's wiring plus black-box runs against this repo's real workflow —
// never a substitute copy of the gate itself (issue #16: the gate is
// installed byte-identical by scripts/rollout-local-ci.sh).
//
// Every gate invocation here is a plan/list run: it parses and reports but
// executes nothing, so the suite stays fast and network-free. The real
// gate run (the publish registry check) is the operator's verification
// step, not a unit test.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

final String repoRoot = Directory.current.path;
final File gate = File('$repoRoot/scripts/local_ci.sh');
final File workflow = File('$repoRoot/.github/workflows/publish-gate.yml');
final File agentsMd = File('$repoRoot/AGENTS.md');

void expectFile(File file, String what) {
  if (!file.existsSync()) {
    fail('$what must exist in the repo: ${file.path}');
  }
}

Future<ProcessResult> runGate(List<String> args) => Process.run(
  'bash',
  [gate.path, ...args],
  workingDirectory: repoRoot,
  stdoutEncoding: utf8,
  stderrEncoding: utf8,
);

void main() {
  test('the committed gate exists and carries the executable bit', () {
    expectFile(gate, 'the local CI gate');
    final modeString = gate.statSync().modeString();
    expect(
      modeString[2],
      'x',
      reason:
          'scripts/local_ci.sh must be owner-executable '
          '(the merge gate is invoked as ./scripts/local_ci.sh); '
          'mode is $modeString',
    );
  });

  test('the committed gate passes a shell syntax check', () async {
    expectFile(gate, 'the local CI gate');
    final result = await Process.run('bash', ['-n', gate.path]);
    expect(result.exitCode, 0, reason: 'bash -n failed:\n${result.stderr}');
  });

  test('the repo still carries the pull_request workflow the gate mirrors', () {
    expectFile(workflow, 'the publish-gate workflow');
    final text = workflow.readAsStringSync();
    expect(
      text,
      contains('pull_request'),
      reason:
          'the gate mirrors a pull_request workflow; '
          'without one there is no gate to run locally',
    );
  });

  test(
    '--plan parses this repo\'s real workflow and executes nothing',
    () async {
      expectFile(gate, 'the local CI gate');
      final result = await runGate(['--plan']);
      expect(result.exitCode, 0, reason: '--plan failed:\n${result.stderr}');
      final out = result.stdout as String;
      expect(
        out,
        contains('publish-gate.yml'),
        reason: 'the plan must name the workflow it mirrors',
      );
      expect(
        out,
        contains('Check every publishable pubspec against the registry'),
        reason: 'the plan must show the publish-gate step',
      );
      expect(
        out,
        contains('(plan only — nothing was executed)'),
        reason: '--plan must not execute steps',
      );
    },
  );

  test('an explicit --workflow path is honored', () async {
    expectFile(gate, 'the local CI gate');
    final result = await runGate([
      '--workflow',
      '.github/workflows/publish-gate.yml',
      '--plan',
    ]);
    expect(result.exitCode, 0, reason: 'stderr:\n${result.stderr}');
    expect(result.stdout, contains('publish-gate.yml'));
  });

  test('a missing workflow path fails with a named error', () async {
    expectFile(gate, 'the local CI gate');
    final result = await runGate(['--workflow', '.github/workflows/nope.yml']);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('workflow not found'));
  });

  test('AGENTS.md documents the gate through the rollout block', () {
    expectFile(agentsMd, 'AGENTS.md');
    final text = agentsMd.readAsStringSync();
    expect(text, contains('<!-- local-ci:begin -->'));
    expect(text, contains('<!-- local-ci:end -->'));
    expect(text, contains('./scripts/local_ci.sh'));
    expect(
      text,
      contains('Canonical copy: `arrrrny/forklift`'),
      reason:
          'the block names the canonical copy the gate must stay '
          'byte-identical to',
    );
  });

  // Regression: the publish-gate registry step is an inline `python3 - <<PY`
  // heredoc; on a host whose python3 has no usable CA bundle (framework build,
  // no cafile, no certifi) every `urllib.request.urlopen` to pub.dev dies with
  // `SSL: CERTIFICATE_VERIFY_FAILED` — issue #18. The step must resolve a
  // usable CA bundle itself (the ambient config, certifi, or a well-known
  // system bundle) rather than emit a raw TLS stacktrace. These tests exercise
  // the committed workflow's own registry snippet against a python whose ambient
  // verify path is forced empty, so the fix is proven where it ships.
  test(
    'the publish-gate registry step recovers a CA bundle when python has none',
    () async {
      expectFile(workflow, 'the publish-gate workflow');
      final text = workflow.readAsStringSync();
      final match = RegExp(
        r'''python3 - <<'PY'\n([\s\S]*?)\n\s*PY''',
      ).firstMatch(text);
      expect(
        match,
        isNotNull,
        reason: 'the registry check must be a python heredoc',
      );
      final snippet = match!.group(1)!;
      expect(
        snippet,
        contains('CERTIFICATE_VERIFY_FAILED'),
        reason:
            'the snippet must name the failure class it defends against '
            '(issue #18)',
      );
      // The heredoc body lives indented under the workflow's `run: |` block
      // scalar; strip the common leading indent so the extracted snippet is a
      // runnable top-level python file.
      String dedent(String src) {
        final lines = src.split('\n');
        var common = -1;
        for (final line in lines) {
          if (line.trim().isEmpty) continue;
          final indent = line.length - line.trimLeft().length;
          if (common < 0 || indent < common) common = indent;
        }
        if (common < 0) common = 0;
        return lines
            .map((l) => l.length >= common ? l.substring(common) : l.trimLeft())
            .join('\n');
      }

      // Only the CA-resolution prologue is under test. The registry loop
      // below `failures = []` needs the network plus real version state — it
      // is the gate's own concern (see the file header: the real gate run is
      // the operator's verification step, not a unit test). Running it here
      // would make `dart test` do live HTTPS calls to pub.dev for every
      // pubspec and invert on exactly the version-bump PRs the gate exists to
      // block. Split it off and exercise the CA decision alone.
      final prologue = dedent(snippet).split('failures = []').first;
      // The registry loop is the gate's own concern (network + real version
      // state), never a unit test's: pin that the extracted prologue carries
      // no request of its own.
      expect(
        prologue,
        isNot(contains('urlopen(url')),
        reason:
            'the extracted prologue must not reach the registry loop — a unit '
            'test must stay network-free',
      );

      // `python3` is not a declared dependency of the unit suite: a missing
      // interpreter is a skip, not a crash. `Process.runSync` THROWS
      // ProcessException when the binary is absent — it does not return a
      // non-zero exit code — so the guard must catch it, or a host without
      // python3 crashes the suite instead of skipping (the exact failure this
      // guard exists to prevent; see prepublish_compile_gate_test.dart).
      bool python3Usable() {
        try {
          return Process.runSync('python3', ['--version']).exitCode == 0;
        } on ProcessException {
          return false;
        }
      }

      if (!python3Usable()) {
        markTestSkipped('python3 is not available on this host');
        return;
      }

      final dir = Directory.systemTemp.createTempSync('issue18');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final script = File('${dir.path}/snippet.py');
      // Print the module-level outcome the step itself branches on, not a
      // second resolver call: the first call is the one that exports
      // SSL_CERT_FILE, so a later call would see an already-repaired
      // environment and prove nothing.
      script.writeAsStringSync(
        '$prologue\nprint("CA_RESULT", _ambient_ok, _bundle_path)\n',
      );
      // Force the interpreter to see NO ambient CA bundle at all: both
      // SSL_CERT_FILE and SSL_CERT_DIR point at nonexistent paths, so the
      // default context loads zero certs — the same shape as the
      // framework-build host in the report. The step must then recover a
      // bundle from certifi or a system path (exit 0), and it must never
      // die on the raw TLS traceback.
      final result = await Process.run(
        'python3',
        [script.path],
        workingDirectory: dir.path,
        environment: {
          'SSL_CERT_FILE': '/nonexistent/ca-bundle.pem',
          'SSL_CERT_DIR': '/nonexistent/certs',
          'PATH': Platform.environment['PATH'] ?? '',
        },
      );
      final out = '${result.stdout}\n${result.stderr}';
      // Assert on the shape of the RAW failure, not on the class name the
      // remedy deliberately quotes: the `::error::` message contains
      // `CERTIFICATE_VERIFY_FAILED` on purpose, so that substring check would
      // fail on the very message this PR adds and make the remedy assertion
      // below unreachable.
      expect(
        out,
        isNot(contains('Traceback')),
        reason:
            'with no ambient CA bundle the step must not die on a raw TLS '
            'traceback (issue #18); it must recover a bundle or name the '
            'SSL_CERT_FILE remedy.\noutput:\n$out',
      );
      expect(
        out,
        isNot(contains('_ssl.c:')),
        reason:
            'the step must not surface a raw OpenSSL traceback (issue #18).\n'
            'output:\n$out',
      );
      if (result.exitCode != 0) {
        expect(
          out,
          contains('SSL_CERT_FILE'),
          reason:
              'when no bundle can be resolved at all, the failure must name '
              'the SSL_CERT_FILE remedy (issue #18)',
        );
      } else {
        // The resolver's contract: it either trusts the ambient config or
        // names a bundle to force — never "nothing found" on a host that has
        // a usable bundle somewhere.
        expect(
          out,
          isNot(contains('CA_RESULT False None')),
          reason:
              'the resolver reported no usable bundle on a host that has one '
              '(issue #18).\noutput:\n$out',
        );
        expect(
          out,
          contains('CA_RESULT '),
          reason: 'the resolver must report its decision (issue #18)',
        );
      }
    },
  );

  test(
    'the publish-gate step names the CA-bundle remedy where a red run reads it',
    () async {
      expectFile(workflow, 'the publish-gate workflow');
      final text = workflow.readAsStringSync();
      // Pin the message itself, scoped to the step: the file's header prose
      // and the `os.environ["SSL_CERT_FILE"] = …` assignment both contain the
      // bare token, so a whole-file substring check passes even if the
      // failure branch loses its remedy.
      expect(
        text,
        contains('no usable CA bundle'),
        reason:
            'the failure message must name what is missing (issue #18) so a '
            'red run explains itself',
      );
      expect(text, contains('SSL_CERT_FILE='));
      // Forcing a bundle must also drop a stale SSL_CERT_DIR: OpenSSL merges
      // both sources, so a leftover operator value would keep contributing
      // unrelated certs alongside the bundle that was just validated.
      expect(
        text,
        contains('os.environ.pop("SSL_CERT_DIR", None)'),
        reason:
            'forcing SSL_CERT_FILE must clear SSL_CERT_DIR so the forced '
            'bundle is authoritative',
      );
    },
  );
}
