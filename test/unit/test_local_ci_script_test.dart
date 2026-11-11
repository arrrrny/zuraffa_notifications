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
}
