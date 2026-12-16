import 'dart:io';

import 'package:test/test.dart';

/// Issue #7 — the example app aborted at launch after `flutter build
/// macos --release` whenever the final sign used a development team:
/// FlutterMacOS.framework (and every other embedded framework) kept its
/// ad-hoc signature, and dyld refuses to map it into a team-signed
/// process — "mapping process and mapped file (non-platform) have
/// different Team IDs".
///
/// The flutter tool only re-signs embedded frameworks when
/// EXPANDED_CODE_SIGN_IDENTITY is resolvable inside its embed phase, so
/// the example project must carry its own re-sign phase, ordered after
/// the embed phase, that signs the nested frameworks/dylibs with the
/// build's expanded identity (the in-build version of
/// example/scripts/sign_local.sh).
void main() {
  final pbxproj = File(
    'example/macos/Runner.xcodeproj/project.pbxproj',
  ).readAsStringSync();

  final shellScripts =
      RegExp(
            r'^\t\t([0-9A-F]{24}) /\* [^*]+ \*/ = \{\n'
            r'.*?'
            r'\t\t\};',
            multiLine: true,
            dotAll: true,
          )
          .allMatches(pbxproj)
          .map((m) {
            final block = m.group(0)!;
            return (
              id: m.group(1)!,
              script:
                  RegExp(r'shellScript = "(.*)"').firstMatch(block)?.group(1) ??
                  '',
            );
          })
          .where((s) => s.script.isNotEmpty)
          .toList();

  final embed = shellScripts.where(
    (s) => s.script.contains('macos_assemble.sh embed'),
  );
  final runnerPhases =
      RegExp(
        r'33CC10EC2044A3C60003C045 /\* Runner \*/ = \{.*?buildPhases = \((.*?)\);',
        multiLine: true,
        dotAll: true,
      ).firstMatch(pbxproj)?.group(1) ??
      '';

  test('Runner embeds FlutterMacOS via the flutter tool embed phase', () {
    expect(embed, isNotEmpty, reason: 'macos_assemble.sh embed phase missing');
  });

  test('a re-sign phase runs after the embed phase', () {
    final resignPhases = shellScripts.where(
      (s) =>
          s.script.contains('codesign') &&
          s.script.contains('EXPANDED_CODE_SIGN_IDENTITY') &&
          !s.script.contains('macos_assemble.sh'),
    );
    expect(
      resignPhases,
      isNotEmpty,
      reason:
          'no build phase re-signs the embedded frameworks with the '
          'build identity — team-signed Runner launches abort under dyld '
          '(issue #7)',
    );
    final embedIndex = runnerPhases.indexOf('3399D490228B24CF009A79C7');
    // Fail loudly if the anchor phase id ever changes; otherwise the
    // ordering check below degrades to greaterThan(-1) and passes anywhere.
    expect(
      embedIndex,
      isNot(-1),
      reason:
          'Runner macos_assemble.sh phase (3399D490228B24CF009A79C7) '
          'missing from the Runner target buildPhases',
    );
    for (final phase in resignPhases) {
      final index = runnerPhases.indexOf(phase.id);
      expect(
        index,
        greaterThan(embedIndex),
        reason:
            'the re-sign phase must run after the embed phase, '
            'otherwise it signs frameworks that are not embedded yet',
      );
    }
  });

  test('the re-sign phase covers nested frameworks, dylibs and the bundle', () {
    final resignPhases = shellScripts.where(
      (s) =>
          s.script.contains('codesign') &&
          s.script.contains('EXPANDED_CODE_SIGN_IDENTITY') &&
          !s.script.contains('macos_assemble.sh'),
    );
    final script = resignPhases.map((s) => s.script).join('\n');
    expect(
      script,
      contains('Contents/Frameworks'),
      reason: 'the embedded frameworks live in Contents/Frameworks',
    );
    expect(script, contains('*.framework'));
    expect(script, contains('*.dylib'));
    expect(
      script,
      contains('CODE_SIGN_ENTITLEMENTS'),
      reason:
          'the bundle itself must be re-signed with the runner '
          'entitlements, like example/scripts/sign_local.sh does',
    );
  });
}
