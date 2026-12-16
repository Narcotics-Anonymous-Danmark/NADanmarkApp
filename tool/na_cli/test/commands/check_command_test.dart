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
  group('commit-msg', () {
    test('accepts a literal message', () async {
      final fixture = _Fixture();

      final code = await fixture.check(
        arguments: ['commit-msg', 'feat(cli): hello'],
      );

      expect(code.value, 0);
    });

    test('confirms the accepted message', () async {
      final fixture = _Fixture();

      await fixture.check(arguments: ['commit-msg', 'feat(cli): hello']);

      expect(fixture.output.single, 'commit message ok: feat(cli): hello');
    });

    test('rejects the file lefthook passes', () async {
      final fixture = _Fixture(files: {'/repo/.git/COMMIT_EDITMSG': 'oops\n'});

      final code = await fixture.check(
        arguments: ['commit-msg', '.git/COMMIT_EDITMSG'],
      );

      expect(code.value, 1);
    });

    test('explains why the file is rejected', () async {
      final fixture = _Fixture(files: {'/repo/.git/COMMIT_EDITMSG': 'oops\n'});

      await fixture.check(arguments: ['commit-msg', '.git/COMMIT_EDITMSG']);

      expect(fixture.errors.single, contains('not a conventional commit'));
    });

    test('without an argument is a usage error', () async {
      final fixture = _Fixture();

      final code = await fixture.check(arguments: ['commit-msg']);

      expect(code.value, 64);
    });
  });

  group('arb', () {
    test('fails on divergence', () async {
      final fixture = _Fixture(files: _divergedArbs);

      final code = await fixture.check(arguments: ['arb']);

      expect(code.value, 1);
    });

    test('reports the divergence', () async {
      final fixture = _Fixture(files: _divergedArbs);

      await fixture.check(arguments: ['arb']);

      expect(fixture.errors, ['arb: missing in app_da.arb: b']);
    });
  });

  group('deps', () {
    test('fails on violations', () async {
      final fixture = _Fixture.violatingLayers();

      final code = await fixture.check(arguments: ['deps']);

      expect(code.value, 1);
    });

    test('walks the workspace members', () async {
      final fixture = _Fixture.violatingLayers();

      await fixture.check(arguments: ['deps']);

      expect(fixture.errors.single, contains('may not depend on na_design'));
      expect(fixture.errors.single, contains('has its own pubspec.lock'));
    });
  });

  group('format', () {
    test('passes when dart format does', () async {
      final fixture = _Fixture();

      final code = await fixture.check(arguments: ['format']);

      expect(code.value, 0);
    });

    test('delegates --check to dart format', () async {
      final fixture = _Fixture();

      await fixture.check(arguments: ['format']);

      expect(fixture.passedThrough, [
        'dart format --line-length=80 --set-exit-if-changed --output=none .',
      ]);
    });
  });

  group('unknown check', () {
    test('is a usage error', () async {
      final fixture = _Fixture();

      final code = await fixture.check(arguments: ['nope']);

      expect(code.value, 64);
    });
  });
}

const Map<String, String> _divergedArbs = {
  '/repo/packages/core/na_l10n/lib/l10n/app_en.arb': '{"a":"A","b":"B"}',
  '/repo/packages/core/na_l10n/lib/l10n/app_da.arb': '{"a":"A"}',
};

final class _Fixture {
  _Fixture({Map<String, String> files = const {}})
    : _files = FileSystemMimic(files: files);

  factory _Fixture.violatingLayers() => _Fixture(
    files: {
      '/repo/pubspec.yaml': aRootPubspec(
        members: const [
          'packages/core/na_kernel',
          'packages/adapters/adapter_x',
        ],
      ),
      '/repo/packages/core/na_kernel/pubspec.yaml': aPubspec(),
      '/repo/packages/adapters/adapter_x/pubspec.yaml': aPubspec(
        name: 'adapter_x',
        dependencies: const ['na_design'],
      ),
      '/repo/packages/adapters/adapter_x/pubspec.lock': '',
    },
  );

  final FileSystemMimic _files;
  final ConsoleMimic _console = ConsoleMimic();
  final ProcessRunnerMimic _processes = ProcessRunnerMimic();

  List<String> get output => _console.outLines;

  List<String> get errors => _console.errLines;

  List<String> get passedThrough => _processes.passedThroughDisplays;

  Future<ExitCode> check({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      processes: _processes,
    ),
    arguments: ['check', ...arguments],
  );
}
