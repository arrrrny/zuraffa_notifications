import 'dart:io';

import 'package:api_summary/api_summary.dart';

/// The workspace API-golden task for the platform implementation packages,
/// which had no api.txt golden. `dart run tool/api_summary.dart --check`
/// verifies each committed golden; with no flag it rewrites them.
const _packages = [
  (
    path: 'packages/zuraffa_notifications_android',
    allowNonPublicTypes: true,
  ),
  (
    path: 'packages/zuraffa_notifications_ios',
    allowNonPublicTypes: true,
  ),
  (
    path: 'packages/zuraffa_notifications_macos',
    allowNonPublicTypes: true,
  ),
];

Future<void> main(List<String> args) async {
  const format = ApiSummaryFormat.text;
  final check = args.contains('--check');

  for (final package in _packages) {
    if (check) {
      await expectApiSummaryClean(
        packagePath: package.path,
        format: format,
        customizer: ApiSummaryCustomizer(
          allowNonPublicTypes: package.allowNonPublicTypes,
        ),
      );
      stdout.writeln('api golden OK: ${package.path}/api.txt');
      continue;
    }

    final summary = await apiSummary(package.path);
    File('${package.path}/api.txt').writeAsStringSync(format.format(summary));
    stdout.writeln('api golden rewritten: ${package.path}/api.txt');
  }
}