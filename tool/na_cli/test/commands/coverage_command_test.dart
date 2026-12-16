@Tags(['unit'])
library;

import 'package:na_cli/src/process/exit_code.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/process_runner_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';

void main() {
  group('--merge', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.coverage(arguments: ['--merge']);

      expect(code.value, 0);
    });

    test('writes merged.lcov.info with repo-relative paths', () async {
      final fixture = _Fixture();

      await fixture.coverage(arguments: ['--merge']);

      expect(
        fixture.files['/repo/coverage/merged.lcov.info'],
        'SF:packages/core/na_kernel/lib/a.dart\nDA:1,1\nDA:2,1\nDA:3,2\n'
        'DA:4,1\nLF:4\nLH:4\nend_of_record\n',
      );
    });

    test('writes summary.md', () async {
      final fixture = _Fixture();

      await fixture.coverage(arguments: ['--merge']);

      expect(
        fixture.files['/repo/coverage/summary.md'],
        contains('| na_kernel | 4/4 | 100.0% | ok |'),
      );
    });

    test('writes the GitHub step summary', () async {
      final fixture = _Fixture();

      await fixture.coverage(arguments: ['--merge']);

      expect(fixture.files['/gh/summary'], contains('## Coverage'));
    });
  });

  group('--check', () {
    test('fails below the floor', () async {
      final fixture = _Fixture(widgetRun: _WidgetRun.missesLineThree);

      final code = await fixture.coverage(arguments: ['--check']);

      expect(code.value, 1);
    });

    test('prints a table of offenders', () async {
      final fixture = _Fixture(widgetRun: _WidgetRun.missesLineThree);

      await fixture.coverage(arguments: ['--check']);

      expect(fixture.errors.single, contains('na_kernel'));
      expect(fixture.errors.single, contains('75.0%'));
    });
  });

  group('--html', () {
    test('still succeeds when genhtml is missing', () async {
      final fixture = _Fixture(genhtml: _Genhtml.missing);

      final code = await fixture.coverage(arguments: ['--html']);

      expect(code.value, 0);
    });

    test('warns when genhtml is missing', () async {
      final fixture = _Fixture(genhtml: _Genhtml.missing);

      await fixture.coverage(arguments: ['--html']);

      expect(fixture.errors.single, contains('genhtml'));
    });
  });
}

enum _WidgetRun { coversLineThree, missesLineThree }

enum _Genhtml { installed, missing }

final class _Fixture {
  factory _Fixture({
    _WidgetRun widgetRun = _WidgetRun.coversLineThree,
    _Genhtml genhtml = _Genhtml.installed,
  }) => _Fixture._(
    files: FileSystemMimic(
      files: {
        '/repo/pubspec.yaml': aRootPubspec(
          members: const ['packages/core/na_kernel'],
        ),
        '/repo/packages/core/na_kernel/pubspec.yaml': aPubspec(),
        '/repo/coverage.yaml': aCoverageYaml(packages: const {'na_kernel': 90}),
        '/repo/coverage/na_kernel.unit.lcov.info': aLcovFile(
          hits: {1: 1, 2: 1, 3: 0, 4: 1},
        ),
        '/repo/coverage/na_kernel.widget.lcov.info': aLcovFile(
          hits: switch (widgetRun) {
            _WidgetRun.coversLineThree => {3: 2},
            _WidgetRun.missesLineThree => {3: 0},
          },
        ),
      },
    ),
    processes: ProcessRunnerMimic(
      responses: switch (genhtml) {
        _Genhtml.installed => const [],
        _Genhtml.missing => [whenMissing(match: 'which genhtml')],
      },
    ),
  );

  _Fixture._({
    required FileSystemMimic files,
    required ProcessRunnerMimic processes,
  }) : _files = files,
       _processes = processes;

  final FileSystemMimic _files;
  final ProcessRunnerMimic _processes;
  final ConsoleMimic _console = ConsoleMimic();

  Map<String, String> get files => _files.texts;

  List<String> get errors => _console.errLines;

  Future<ExitCode> coverage({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      processes: _processes,
      environment: const {'GITHUB_STEP_SUMMARY': '/gh/summary'},
    ),
    arguments: ['coverage', ...arguments],
  );
}
