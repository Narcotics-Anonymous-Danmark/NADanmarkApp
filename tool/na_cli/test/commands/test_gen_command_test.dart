@Tags(['unit'])
library;

import 'package:na_cli/src/fs/file_path.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/process_runner_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';

void main() {
  FileSystemMimic workspace() => FileSystemMimic(
    files: {
      '/repo/pubspec.yaml': aRootPubspec(
        members: const [
          'app',
          'packages/core/na_kernel',
          'packages/core/na_design',
          'packages/adapters/adapter_x',
        ],
      ),
      appPubspecPath: aPubspec(name: 'na_app', dependencies: const ['flutter']),
      '/repo/packages/core/na_kernel/pubspec.yaml': aPubspec(
        devDependencies: const ['build_runner'],
      ),
      '/repo/packages/core/na_kernel/test/a_test.dart': '',
      '/repo/packages/core/na_design/pubspec.yaml': aPubspec(
        name: 'na_design',
        dependencies: const ['flutter'],
      ),
      '/repo/packages/core/na_design/test/w_test.dart': '',
      '/repo/packages/adapters/adapter_x/pubspec.yaml': aPubspec(
        name: 'adapter_x',
        devDependencies: const ['pigeon'],
      ),
      '/repo/packages/adapters/adapter_x/pigeons/b_api.dart': '',
      '/repo/packages/adapters/adapter_x/pigeons/a_api.dart': '',
      '/repo/packages/adapters/adapter_x/pigeons/notes.txt': '',
    },
  );

  test(
    'test unit widget runs each member with the right tool and summarises',
    () async {
      final console = ConsoleMimic();
      final runner = ProcessRunnerMimic(
        responses: [
          whenRun(
            match: 'flutter test --tags widget',
            exitCode: 1,
            stdout: 'boom',
          ),
        ],
      );
      final code = await runCli(
        context: aContext(
          files: workspace(),
          console: console,
          processes: runner,
        ),
        arguments: ['test', 'unit', 'widget'],
      );
      expect(code.value, 1);
      expect(runner.displays, [
        'dart test --tags unit',
        'flutter test --tags unit',
        'flutter test --tags widget',
      ]);
      expect(console.outLines.last, contains('na_design:widget  failed'));
      expect(console.outLines.last, contains('na_kernel:unit    passed'));
    },
  );

  test('suites with no matching tags are skipped, not failed', () async {
    final console = ConsoleMimic();
    final runner = ProcessRunnerMimic(
      responses: [
        whenRun(match: 'dart test --tags unit', exitCode: 79),
        whenRun(
          match: 'flutter test --tags unit',
          stdout: 'No tests match the requested tag selectors',
        ),
      ],
    );
    final code = await runCli(
      context: aContext(
        files: workspace(),
        console: console,
        processes: runner,
      ),
      arguments: ['test', 'unit'],
    );
    expect(code.value, 0);
    expect(console.outLines.last, contains('na_kernel:unit  skipped'));
    expect(console.outLines.last, contains('na_design:unit  skipped'));
  });

  test('dart coverage starts from an empty raw directory', () async {
    final console = ConsoleMimic();
    final files = workspace();
    await runCli(
      context: aContext(
        files: files,
        console: console,
        processes: ProcessRunnerMimic(),
      ),
      arguments: ['test', 'unit', '--package', 'na_kernel', '--coverage'],
    );
    expect(files.deleted, ['/repo/packages/core/na_kernel/coverage/raw/unit']);
  });

  test('without coverage nothing is deleted', () async {
    final console = ConsoleMimic();
    final files = workspace();
    await runCli(
      context: aContext(
        files: files,
        console: console,
        processes: ProcessRunnerMimic(),
      ),
      arguments: ['test', 'unit', '--package', 'na_kernel'],
    );
    expect(files.deleted, isEmpty);
  });

  test('a skipped dart suite does not run format_coverage', () async {
    final console = ConsoleMimic();
    final runner = ProcessRunnerMimic(
      responses: [whenRun(match: 'dart test --tags unit', exitCode: 79)],
    );
    await runCli(
      context: aContext(
        files: workspace(),
        console: console,
        processes: runner,
      ),
      arguments: ['test', 'unit', '--package', 'na_kernel', '--coverage'],
    );
    expect(
      runner.displays.where((final d) => d.contains('format_coverage')),
      isEmpty,
    );
  });

  test('acceptance and e2e run in app/ and collect patrol coverage', () async {
    final console = ConsoleMimic();
    final files = workspace()
      ..writeText(
        path: const FilePath('/repo/app/coverage/patrol_lcov.info'),
        text: 'SF:x',
      );
    final runner = ProcessRunnerMimic();
    final code = await runCli(
      context: aContext(files: files, console: console, processes: runner),
      arguments: [
        'test',
        'e2e',
        'ios',
        'acceptance',
        '--device',
        'UDID-1',
        '--coverage',
      ],
    );
    expect(code.value, 0);
    const acceptance =
        'flutter test test_acceptance --coverage '
        '--coverage-path /repo/coverage/na_app.acceptance.lcov.info';
    const e2e =
        'patrol test --coverage -d UDID-1 '
        '--dart-define-from-file=../env/test.json';
    expect(runner.passedThroughDisplays, [acceptance, e2e]);
    expect(
      runner.passedThrough.every(
        (final c) => c.workingDirectory.value == '/repo/app',
      ),
      isTrue,
    );
    expect(files.texts['/repo/coverage/e2e-ios.lcov.info'], 'SF:x');
    expect(files.deleted, ['/repo/app/integration_test/test_bundle.dart']);
  });

  test('--file, --name and --update-goldens reach the runner', () async {
    final console = ConsoleMimic();
    final runner = ProcessRunnerMimic();
    final code = await runCli(
      context: aContext(
        files: workspace(),
        console: console,
        processes: runner,
      ),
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
    expect(runner.displays, [
      'flutter test test/w_test.dart --plain-name renders --update-goldens',
    ]);
    expect(
      runner.captured.single.workingDirectory.value,
      '/repo/packages/core/na_design',
    );
  });

  test('acceptance honours --name and --update-goldens', () async {
    final console = ConsoleMimic();
    final runner = ProcessRunnerMimic();
    await runCli(
      context: aContext(
        files: workspace(),
        console: console,
        processes: runner,
      ),
      arguments: ['test', 'acceptance', '--name', 'login', '--update-goldens'],
    );
    expect(runner.passedThroughDisplays, [
      'flutter test test_acceptance --plain-name login --update-goldens',
    ]);
  });

  test('e2e --develop runs patrol develop with the target', () async {
    final console = ConsoleMimic();
    final runner = ProcessRunnerMimic();
    await runCli(
      context: aContext(
        files: workspace(),
        console: console,
        processes: runner,
      ),
      arguments: [
        'test',
        'e2e',
        '--develop',
        '--target',
        'integration_test/x_test.dart',
      ],
    );
    expect(runner.passedThroughDisplays, [
      'patrol develop -t integration_test/x_test.dart',
    ]);
  });

  test(
    'gen all runs pub get then gen-l10n and fails on untranslated messages',
    () async {
      final console = ConsoleMimic();
      final files = workspace()
        ..writeText(
          path: const FilePath('/repo/packages/core/na_l10n/untranslated.json'),
          text: '{"da": ["hello"]}',
        );
      final runner = ProcessRunnerMimic();
      final code = await runCli(
        context: aContext(files: files, console: console, processes: runner),
        arguments: ['gen', 'all'],
      );
      expect(code.value, 1);
      expect(runner.passedThroughDisplays, [
        'flutter pub get',
        'dart run build_runner build --delete-conflicting-outputs',
        'dart run pigeon --input pigeons/a_api.dart',
        'dart run pigeon --input pigeons/b_api.dart',
        'flutter gen-l10n',
      ]);
      expect(
        runner.passedThrough.last.workingDirectory.value,
        '/repo/packages/core/na_l10n',
      );
      expect(console.errLines.single, contains('untranslated messages remain'));
    },
  );

  test(
    'gen json runs build_runner only where it is a dev dependency',
    () async {
      final console = ConsoleMimic();
      final runner = ProcessRunnerMimic();
      final code = await runCli(
        context: aContext(
          files: workspace(),
          console: console,
          processes: runner,
        ),
        arguments: ['gen', 'json'],
      );
      expect(code.value, 0);
      expect(runner.passedThroughDisplays, [
        'dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(
        runner.passedThrough.single.workingDirectory.value,
        '/repo/packages/core/na_kernel',
      );
    },
  );

  test('gen pigeon runs each schema of packages using pigeon', () async {
    final runner = ProcessRunnerMimic();
    final code = await runCli(
      context: aContext(
        files: workspace(),
        console: ConsoleMimic(),
        processes: runner,
      ),
      arguments: ['gen', 'pigeon'],
    );
    expect(code.value, 0);
    expect(runner.passedThroughDisplays, [
      'dart run pigeon --input pigeons/a_api.dart',
      'dart run pigeon --input pigeons/b_api.dart',
    ]);
    expect(
      runner.passedThrough.first.workingDirectory.value,
      '/repo/packages/adapters/adapter_x',
    );
  });
}
