@Tags(['unit'])
library;

import 'package:na_cli/src/process/command_line.dart';
import 'package:na_cli/src/process/exit_code.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/process_runner_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';

void main() {
  group('test unit widget', () {
    test('fails when a suite fails', () async {
      final fixture = _Fixture.failingWidgetTests();

      final code = await fixture.cli(arguments: ['test', 'unit', 'widget']);

      expect(code.value, 1);
    });

    test('runs each member with the right tool', () async {
      final fixture = _Fixture.failingWidgetTests();

      await fixture.cli(arguments: ['test', 'unit', 'widget']);

      expect(fixture.commands, [
        'dart test --tags unit',
        'flutter test --tags unit',
        'flutter test --tags widget',
      ]);
    });

    test('summarises the suites', () async {
      final fixture = _Fixture.failingWidgetTests();

      await fixture.cli(arguments: ['test', 'unit', 'widget']);

      expect(fixture.output.last, contains('na_design:widget  failed'));
      expect(fixture.output.last, contains('na_kernel:unit    passed'));
    });
  });

  group('suites with no matching tags', () {
    test('do not fail the run', () async {
      final fixture = _Fixture.withoutMatchingTags();

      final code = await fixture.cli(arguments: ['test', 'unit']);

      expect(code.value, 0);
    });

    test('are reported as skipped', () async {
      final fixture = _Fixture.withoutMatchingTags();

      await fixture.cli(arguments: ['test', 'unit']);

      expect(fixture.output.last, contains('na_kernel:unit  skipped'));
      expect(fixture.output.last, contains('na_design:unit  skipped'));
    });
  });

  group('dart coverage', () {
    test('starts from an empty raw directory', () async {
      final fixture = _Fixture();

      await fixture.cli(
        arguments: ['test', 'unit', '--package', 'na_kernel', '--coverage'],
      );

      expect(fixture.deleted, [
        '/repo/packages/core/na_kernel/coverage/raw/unit',
      ]);
    });

    test('without coverage nothing is deleted', () async {
      final fixture = _Fixture();

      await fixture.cli(arguments: ['test', 'unit', '--package', 'na_kernel']);

      expect(fixture.deleted, isEmpty);
    });

    test('a skipped dart suite does not run format_coverage', () async {
      final fixture = _Fixture(
        responses: [whenRun(match: 'dart test --tags unit', exitCode: 79)],
      );

      await fixture.cli(
        arguments: ['test', 'unit', '--package', 'na_kernel', '--coverage'],
      );

      expect(
        fixture.commands.where((final d) => d.contains('format_coverage')),
        isEmpty,
      );
    });
  });

  group('acceptance and e2e', () {
    test('succeed', () async {
      final fixture = _Fixture(extra: _Extra.patrolCoverage);

      final code = await fixture.cli(arguments: _acceptanceAndE2e);

      expect(code.value, 0);
    });

    test('run the acceptance tests and patrol', () async {
      final fixture = _Fixture(extra: _Extra.patrolCoverage);

      await fixture.cli(arguments: _acceptanceAndE2e);

      expect(fixture.passedThroughDisplays, [_acceptance, _e2e]);
    });

    test('run in app/', () async {
      final fixture = _Fixture(extra: _Extra.patrolCoverage);

      await fixture.cli(arguments: _acceptanceAndE2e);

      expect(
        fixture.passedThrough.map((final c) => c.workingDirectory.value),
        everyElement('/repo/app'),
      );
    });

    test('collect patrol coverage', () async {
      final fixture = _Fixture(extra: _Extra.patrolCoverage);

      await fixture.cli(arguments: _acceptanceAndE2e);

      expect(fixture.files['/repo/coverage/e2e-ios.lcov.info'], 'SF:x');
    });

    test('remove the generated test bundle', () async {
      final fixture = _Fixture(extra: _Extra.patrolCoverage);

      await fixture.cli(arguments: _acceptanceAndE2e);

      expect(fixture.deleted, [
        '/repo/app/integration_test/test_bundle.dart',
      ]);
    });
  });

  group('packages without tests at a level', () {
    test('get no job', () async {
      final fixture = _Fixture();

      await fixture.cli(arguments: ['test', 'widget']);

      expect(fixture.commands, ['flutter test --tags widget']);
    });
  });

  group('runner options', () {
    test('--file, --name and --update-goldens reach the runner', () async {
      final fixture = _Fixture();

      final code = await fixture.cli(
        arguments: [
          'test',
          'widget',
          '--file',
          'packages/core/na_design/test/w_test.dart',
          '--name',
          'renders',
          '--update-goldens',
        ],
      );

      expect(code.value, 0);
      expect(fixture.commands, [
        'flutter test test/w_test.dart --plain-name renders --update-goldens',
      ]);
    });

    test('--file runs in the owning package', () async {
      final fixture = _Fixture();

      await fixture.cli(
        arguments: [
          'test',
          'widget',
          '--file',
          'packages/core/na_design/test/w_test.dart',
        ],
      );

      expect(
        fixture.captured.single.workingDirectory.value,
        '/repo/packages/core/na_design',
      );
    });

    test('acceptance honours --name and --update-goldens', () async {
      final fixture = _Fixture();

      await fixture.cli(
        arguments: [
          'test',
          'acceptance',
          '--name',
          'login',
          '--update-goldens',
        ],
      );

      expect(fixture.passedThroughDisplays, [
        'flutter test test_acceptance --plain-name login --update-goldens',
      ]);
    });

    test('e2e --develop runs patrol develop with the target', () async {
      final fixture = _Fixture();

      await fixture.cli(
        arguments: [
          'test',
          'e2e',
          '--develop',
          '--target',
          'integration_test/x_test.dart',
        ],
      );

      expect(fixture.passedThroughDisplays, [
        'patrol develop -t integration_test/x_test.dart',
      ]);
    });
  });

  group('gen all', () {
    test('fails on untranslated messages', () async {
      final fixture = _Fixture(extra: _Extra.untranslatedMessages);

      final code = await fixture.cli(arguments: ['gen', 'all']);

      expect(code.value, 1);
      expect(
        fixture.errors.single,
        contains('untranslated messages remain'),
      );
    });

    test('runs pub get, the generators, then gen-l10n', () async {
      final fixture = _Fixture(extra: _Extra.untranslatedMessages);

      await fixture.cli(arguments: ['gen', 'all']);

      expect(fixture.passedThroughDisplays, [
        'flutter pub get',
        'dart run build_runner build --delete-conflicting-outputs',
        'dart run pigeon --input pigeons/a_api.dart',
        'dart run pigeon --input pigeons/b_api.dart',
        'dart format --line-length=80 lib',
        'flutter gen-l10n',
      ]);
    });

    test('runs gen-l10n in na_l10n', () async {
      final fixture = _Fixture(extra: _Extra.untranslatedMessages);

      await fixture.cli(arguments: ['gen', 'all']);

      expect(
        fixture.passedThrough.last.workingDirectory.value,
        '/repo/packages/core/na_l10n',
      );
    });
  });

  group('gen json', () {
    test('runs build_runner only where it is a dev dependency', () async {
      final fixture = _Fixture();

      final code = await fixture.cli(arguments: ['gen', 'json']);

      expect(code.value, 0);
      expect(fixture.passedThroughDisplays, [
        'dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(
        fixture.passedThrough.single.workingDirectory.value,
        '/repo/packages/core/na_kernel',
      );
    });
  });

  group('gen pigeon', () {
    test('runs each schema of packages using pigeon', () async {
      final fixture = _Fixture();

      final code = await fixture.cli(arguments: ['gen', 'pigeon']);

      expect(code.value, 0);
      expect(fixture.passedThroughDisplays, [
        'dart run pigeon --input pigeons/a_api.dart',
        'dart run pigeon --input pigeons/b_api.dart',
        'dart format --line-length=80 lib',
      ]);
      expect(
        fixture.passedThrough.first.workingDirectory.value,
        '/repo/packages/adapters/adapter_x',
      );
    });
  });
}

const List<String> _acceptanceAndE2e = [
  'test',
  'e2e',
  'ios',
  'acceptance',
  '--device',
  'UDID-1',
  '--coverage',
];

const String _acceptance =
    'flutter test test_acceptance --coverage '
    '--coverage-path /repo/coverage/na_app.acceptance.lcov.info';

const String _e2e =
    'patrol test --coverage -d UDID-1 '
    '--dart-define-from-file=../env/test.json';

enum _Extra { none, patrolCoverage, untranslatedMessages }

const String _unitTagged = "@Tags(['unit'])";

const String _widgetTagged = "@Tags(['widget'])";

final class _Fixture {
  factory _Fixture({
    List<ScriptedResponse> responses = const [],
    _Extra extra = _Extra.none,
  }) => _Fixture._(
    runner: ProcessRunnerMimic(responses: responses),
    files: _workspace(extra: extra),
  );

  factory _Fixture.failingWidgetTests() => _Fixture(
    responses: [
      whenRun(match: 'flutter test --tags widget', exitCode: 1, stdout: 'boom'),
    ],
  );

  factory _Fixture.withoutMatchingTags() => _Fixture(
    responses: [
      whenRun(match: 'dart test --tags unit', exitCode: 79),
      whenRun(
        match: 'flutter test --tags unit',
        stdout: 'No tests match the requested tag selectors',
      ),
    ],
  );

  _Fixture._({
    required ProcessRunnerMimic runner,
    required FileSystemMimic files,
  }) : _runner = runner,
       _files = files;

  static FileSystemMimic _workspace({required _Extra extra}) => FileSystemMimic(
    files: {
      '/repo/pubspec.yaml': aRootPubspec(
        members: const [
          'app',
          'packages/core/na_kernel',
          'packages/core/na_design',
          'packages/adapters/adapter_x',
        ],
      ),
      appPubspecPath: aPubspec(
        name: 'na_app',
        dependencies: const ['flutter'],
      ),
      '/repo/packages/core/na_kernel/pubspec.yaml': aPubspec(
        devDependencies: const ['build_runner'],
      ),
      '/repo/packages/core/na_kernel/test/a_test.dart': _unitTagged,
      '/repo/packages/core/na_design/pubspec.yaml': aPubspec(
        name: 'na_design',
        dependencies: const ['flutter'],
      ),
      '/repo/packages/core/na_design/test/w_test.dart': _widgetTagged,
      '/repo/packages/core/na_design/test/unit/u_test.dart': _unitTagged,
      '/repo/packages/adapters/adapter_x/pubspec.yaml': aPubspec(
        name: 'adapter_x',
        devDependencies: const ['pigeon'],
      ),
      '/repo/packages/adapters/adapter_x/pigeons/b_api.dart': '',
      '/repo/packages/adapters/adapter_x/pigeons/a_api.dart': '',
      '/repo/packages/adapters/adapter_x/pigeons/notes.txt': '',
      ...switch (extra) {
        _Extra.none => const {},
        _Extra.patrolCoverage => const {
          '/repo/app/coverage/patrol_lcov.info': 'SF:x',
        },
        _Extra.untranslatedMessages => const {
          '/repo/packages/core/na_l10n/untranslated.json': '{"da": ["hello"]}',
        },
      },
    },
  );

  final ProcessRunnerMimic _runner;
  final FileSystemMimic _files;
  final ConsoleMimic _console = ConsoleMimic();

  List<String> get commands => _runner.displays;

  List<String> get passedThroughDisplays => _runner.passedThroughDisplays;

  List<CommandLine> get passedThrough => _runner.passedThrough;

  List<CommandLine> get captured => _runner.captured;

  List<String> get output => _console.outLines;

  List<String> get errors => _console.errLines;

  List<String> get deleted => _files.deleted;

  Map<String, String> get files => _files.texts;

  Future<ExitCode> cli({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      processes: _runner,
    ),
    arguments: arguments,
  );
}
