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

/// The registry check's python source — the workflow's `python3 - <<'PY'`
/// heredoc, dedented so it is a runnable top-level python file.
String _registrySnippet() {
  final text = workflow.readAsStringSync();
  final match = RegExp(
    r'''python3 - <<'PY'\n([\s\S]*?)\n\s*PY''',
  ).firstMatch(text);
  return match == null ? '' : _dedent(match.group(1)!);
}

/// Strip the common leading indent of [src]: the heredoc body lives indented
/// under the workflow's `run: |` block scalar.
String _dedent(String src) {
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

/// The source of the top-level `def <name>(...)` in [source], ending at the
/// first line that is neither blank nor indented.
String _pythonFunction(String source, String name) {
  final lines = source.split('\n');
  final start = lines.indexWhere(
    (l) => !l.startsWith(' ') && l.trimLeft().startsWith('def $name('),
  );
  if (start < 0) return '';
  final body = <String>[];
  for (var i = start; i < lines.length; i++) {
    final line = lines[i];
    if (i > start && line.trim().isNotEmpty && !line.startsWith(' ')) break;
    body.add(line);
  }
  return body.join('\n').trimRight();
}

/// The block that starts at [firstLine] in [source] and runs through its
/// indented body.
String _pythonBlock(String source, String firstLine) {
  final lines = source.split('\n');
  final start = lines.indexWhere((l) => l.trim() == firstLine.trim());
  if (start < 0) return '';
  final body = <String>[lines[start]];
  for (var i = start + 1; i < lines.length; i++) {
    final line = lines[i];
    if (line.trim().isNotEmpty && !line.startsWith(' ')) break;
    body.add(line);
  }
  return body.join('\n').trimRight();
}

/// The `branches:` list of the workflow's `push:` trigger, as written.
List<String> _pushBranches(String workflowText) {
  final lines = workflowText.split('\n');
  final on = lines.indexWhere((l) => l.trim() == 'on:');
  if (on < 0) return const [];
  var pushIndent = -1;
  for (var i = on + 1; i < lines.length; i++) {
    final line = lines[i];
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final indent = line.length - line.trimLeft().length;
    if (indent == 0) break;
    final key = line.trimLeft();
    if (pushIndent < 0) {
      if (key.startsWith('push:')) pushIndent = indent;
      continue;
    }
    if (indent <= pushIndent) break;
    final match = RegExp(r'branches:\s*\[(.*?)\]').firstMatch(key);
    if (match == null) continue;
    return match
        .group(1)!
        .split(',')
        .map((s) => s.trim().replaceAll(RegExp(r'''['"]'''), ''))
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return const [];
}

/// The repository's default branch: what the checkout's own `origin/HEAD`
/// reports.
String _defaultBranch() {
  for (final args in const <List<String>>[
    ['symbolic-ref', '--short', 'refs/remotes/origin/HEAD'],
    ['rev-parse', '--abbrev-ref', 'origin/HEAD'],
  ]) {
    final result = Process.runSync('git', args, workingDirectory: repoRoot);
    if (result.exitCode != 0) continue;
    final out = (result.stdout as String).trim();
    if (out.isEmpty || out == 'HEAD' || out == 'origin/HEAD') continue;
    return out.startsWith('origin/') ? out.substring('origin/'.length) : out;
  }
  // No origin/HEAD: the pin cannot be derived here. Fail loudly (skip)
  // rather than compare the workflow against a constant — the fallback
  // would make this test a tautology (it asserts 'master' against 'master'
  // and stays green through a default-branch rename).
  markTestSkipped('origin/HEAD is not resolvable in this checkout');
  return '';
}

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

  // Acceptance #1 (issue #59): the canonical zuraffa_ci activation contract is
  // committed, executable, and is the current guard — not the older
  // zuraffa_core 8.0.0-dev template (which lacks the pin-floor/satisfies helpers).
  test(
    'scripts/zci_engine.sh exists, is executable, and is the canonical zuraffa_ci guard',
    () {
      final eng = File('$repoRoot/scripts/zci_engine.sh');
      expectFile(eng, 'the zci_engine.sh activation contract');
      expect(
        eng.statSync().modeString()[2],
        'x',
        reason: 'scripts/zci_engine.sh must be owner-executable',
      );
      final text = eng.readAsStringSync();
      expect(
        text,
        contains('zci_engine_guard'),
        reason: 'the canonical guard must be defined',
      );
      expect(
        text,
        contains('zci_engine_satisfies'),
        reason:
            'canonical zuraffa_ci 1.5.7/1.5.8 guard (zuraffa_core 8.0.0-dev bundles an older template)',
      );
      expect(
        text,
        contains('zci_engine_floor'),
        reason: 'canonical guard includes the pin-floor helper',
      );
    },
  );

  // Acceptance #2 (issue #59): local_ci.sh is the thin zuraffa_ci adapter — it
  // sources the activation contract, guards the ^1.5.7 pin, and invokes the
  // zuraffa_ci local_ci engine (not a vendored engine).
  test(
    'scripts/local_ci.sh is the thin zuraffa_ci adapter: sources zci_engine.sh, guards ^1.5.7, invokes zuraffa_ci:local_ci',
    () {
      final text = gate.readAsStringSync();
      expect(
        text,
        contains('zci_engine.sh'),
        reason: 'must source the activation contract',
      );
      expect(
        text,
        contains('zci_engine_guard'),
        reason: 'must call zci_engine_guard',
      );
      expect(
        text,
        contains('ZURAFFA_CI_VERSION:=^1.5.7'),
        reason: 'must default the pin to ^1.5.7 per issue #59',
      );
      expect(
        text,
        contains('zuraffa_ci:local_ci'),
        reason: 'must invoke the zuraffa_ci local_ci engine',
      );
    },
  );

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

  // Acceptance #3 (issue #59): the thin gate's dry run exits 0 and prints the
  // standardized job plan. The repo's workflows are all parked on
  // workflow_dispatch (no pull_request trigger), so the engine plans them as a
  // stopgap and still exits 0 — see the parked-workflow refusal test below.
  test(
    'bash scripts/local_ci.sh --dry-run exits 0 and prints the standardized job plan',
    () async {
      expectFile(gate, 'the local CI gate');
      final result = await runGate(['--dry-run']);
      expect(result.exitCode, 0, reason: '--dry-run failed:\n${result.stderr}');
      final out = result.stdout as String;
      expect(
        out,
        contains('publish-gate.yml'),
        reason: 'the plan must name the workflows',
      );
      expect(
        out,
        contains('registry-resolvable'),
        reason: 'the plan must show the publish-gate job',
      );
    },
  );

  // The repo's workflows are parked on workflow_dispatch, so an explicit
  // --workflow under the default pull_request event is refused by the engine
  // with a named error — the accurate new-contract behavior (the retired
  // standalone engine planned parked workflows; the zuraffa_ci gate does not).
  test(
    '--workflow on a parked (non-pull_request) workflow is refused with a named error',
    () async {
      expectFile(gate, 'the local CI gate');
      final result = await runGate([
        '--plan',
        '--workflow',
        '.github/workflows/publish-gate.yml',
      ]);
      expect(
        result.exitCode,
        isNot(0),
        reason: 'expected refusal for a parked workflow',
      );
      final out = '${result.stdout}\n${result.stderr}';
      expect(
        out,
        contains('no pull_request workflow found'),
        reason: 'must name the parked-workflow refusal',
      );
    },
  );

  // Parked repo: no workflow carries a pull_request trigger, so ANY --workflow
  // path under the default event — existing or not — resolves to the engine's
  // event-level named refusal rather than a per-file "not found" (verified:
  // the engine checks the event trigger before the path). A missing path
  // cannot be isolated under the default event here, so this test covers the
  // default-event parked-workflow refusal with a non-existent path.
  test(
    'a --workflow path under the default event is refused with the named parked-workflow refusal',
    () async {
      expectFile(gate, 'the local CI gate');
      final result = await runGate([
        '--plan',
        '--workflow',
        '.github/workflows/nope.yml',
      ]);
      expect(result.exitCode, isNot(0));
      final out = '${result.stdout}\n${result.stderr}';
      expect(
        out,
        contains('no pull_request workflow found'),
        reason:
            'must name the parked-workflow refusal, not a per-file not-found',
      );
    },
  );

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

      // Only the CA-resolution prologue is under test. The registry loop
      // below `failures = []` needs the network plus real version state — it
      // is the gate's own concern (see the file header: the real gate run is
      // the operator's verification step, not a unit test). Running it here
      // would make `dart test` do live HTTPS calls to pub.dev for every
      // pubspec and invert on exactly the version-bump PRs the gate exists to
      // block. Split it off and exercise the CA decision alone.
      final prologue = _dedent(snippet).split('failures = []').first;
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

  // Regression (issue #23): the `push` half of the trigger named `main` — a
  // branch this repository does not have; its default branch is `master` — so
  // the post-merge check never ran and only the `pull_request` half guarded
  // the gate. A branch filter naming a branch that does not exist is
  // invisible in a green run, so pin the list against the default branch the
  // checkout itself reports.
  test('the publish-gate push trigger targets the default branch', () {
    expectFile(workflow, 'the publish-gate workflow');
    final expected = _defaultBranch();
    final text = workflow.readAsStringSync();
    final pushBranches = _pushBranches(text);
    if (pushBranches.isEmpty) {
      // Parked on workflow_dispatch (fleet #1185): this private repo's
      // Actions are billing-blocked, so an active trigger only adds a
      // permanently-red check. The default-branch pin below still guards the
      // push trigger the moment it is re-enabled (the re-enable steps are
      // documented at the top of the workflow).
      expect(
        text,
        matches(RegExp(r'on:\s*\n\s*workflow_dispatch:')),
        reason:
            'no push trigger is allowed only while parked on '
            'workflow_dispatch',
      );
      return;
    }
    expect(
      pushBranches,
      [expected],
      reason:
          'the push trigger must name the default branch ($expected); any '
          'other branch is a trigger that can never fire (issue #23)',
    );
  });

  // Regression (issue #23): the registry loop retried every URLError, and a
  // TLS configuration failure arrives as one — so it slept 5s + 10s per
  // pubspec before reporting the same host failure, multiplied across every
  // publishable pubspec on the framework build. The classification lives in a
  // named function so this exercises it without a network call.
  test('the registry loop does not retry a certificate-verification failure as '
      'transient', () async {
    expectFile(workflow, 'the publish-gate workflow');
    final snippet = _registrySnippet();
    expect(
      snippet,
      isNotEmpty,
      reason: 'the registry check must be a python heredoc',
    );

    final handler = _pythonBlock(
      snippet,
      'except (urllib.error.URLError, TimeoutError, ssl.SSLError) as e:',
    );
    expect(
      handler,
      isNotEmpty,
      reason:
          'the registry loop must handle URLError/TimeoutError/SSLError '
          '(a TLS error raised while the body is read propagates bare — '
          'issubclass(ssl.SSLError, urllib.error.URLError) is false)',
    );
    expect(
      handler,
      contains('_is_transient('),
      reason:
          'the retry decision must classify the error before it sleeps '
          '(issue #23)',
    );
    expect(
      handler,
      contains('time.sleep'),
      reason: 'a genuinely transient failure is still retried',
    );
    // A bare `contains('continue')` matches the loop's own retry arm and
    // holds even if the non-transient branch were deleted outright; pin the
    // ordering and the message so the test bites.
    final guard = handler.indexOf('_is_transient(');
    final sleep = handler.indexOf('time.sleep');
    expect(guard, isNonNegative);
    expect(sleep, isNonNegative);
    expect(
      guard,
      lessThan(sleep),
      reason: 'the TLS check must run before any backoff',
    );
    expect(handler, contains('not transient, not retried'));

    // `python3` is not a declared dependency of the unit suite: a missing
    // interpreter is a skip, not a crash.
    final python = Process.runSync('python3', ['--version']);
    if (python.exitCode != 0) {
      markTestSkipped('python3 is not available on this host');
      return;
    }

    final classify = _pythonFunction(snippet, '_is_transient');
    expect(
      classify,
      isNotEmpty,
      reason:
          'the retry classification must be a named _is_transient(exc) '
          'function so it is testable off the registry (issue #23)',
    );

    final dir = Directory.systemTemp.createTempSync('issue23');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final driver = File('${dir.path}/transient.py');
    // The exception shapes are the ones the loop actually sees: an
    // SSLCertVerificationError raised bare or wrapped in the URLError that
    // urlopen hands back — the only TLS failure that is a host fact (issue
    // #23) — plus the transient failures that must keep their retry,
    // including generic TLS errors (`SSLEOFError`, a handshake truncated
    // mid-negotiation): narrowing the net to the certificate-verification
    // failure must not reclassify those blips.
    driver.writeAsStringSync('''
import ssl
import urllib.error

$classify

CASES = [
    ('tls-cert-verify-urledror',
     lambda: urllib.error.URLError(
         ssl.SSLCertVerificationError(1, 'certificate verify failed'))),
    ('tls-cert-verify',
     lambda: ssl.SSLCertVerificationError(1, 'certificate verify failed')),
    ('tls-eof',
     lambda: ssl.SSLEOFError(8, 'EOF occurred in violation of protocol')),
    ('tls-error-reason',
     lambda: urllib.error.URLError(ssl.SSLError('tls handshake failed'))),
    ('timeout', lambda: TimeoutError('timed out')),
    ('connect-reset',
     lambda: urllib.error.URLError(ConnectionResetError('reset by peer'))),
    ('dns', lambda: urllib.error.URLError('nodename nor servname provided')),
]

for case_name, make in CASES:
    print('CASE', case_name, str(_is_transient(make())).lower())
''');
    final result = await Process.run('python3', [
      driver.path,
    ], workingDirectory: dir.path);
    final out = '${result.stdout}\n${result.stderr}';
    const expected = <String, bool>{
      'tls-cert-verify-urledror': false,
      'tls-cert-verify': false,
      'tls-eof': true,
      'tls-error-reason': true,
      'timeout': true,
      'connect-reset': true,
      'dns': true,
    };
    for (final entry in expected.entries) {
      expect(
        out,
        contains('CASE ${entry.key} ${entry.value}'),
        reason:
            '_is_transient classified ${entry.key} wrong (transient='
            '${entry.value})\noutput:\n$out',
      );
    }
  });
}
