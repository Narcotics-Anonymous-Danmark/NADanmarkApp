@Tags(['unit'])
library;

import 'package:na_cli/src/process/exit_code.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';

void main() {
  group('--print', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.version(arguments: ['--print']);

      expect(code.value, 0);
    });

    test('shows the current version', () async {
      final fixture = _Fixture();

      await fixture.version(arguments: ['--print']);

      expect(
        fixture.output.single,
        'version 2.0.0 build 1 code 1120000001 tag 2.0.0',
      );
    });

    test('does not write', () async {
      final fixture = _Fixture();

      await fixture.version(arguments: ['--print']);

      expect(fixture.files[appPubspecPath], contains('2.0.0+1120000001'));
    });
  });

  group('--json', () {
    test('without a version prints the current values', () async {
      final fixture = _Fixture();

      final code = await fixture.version(arguments: ['--json']);

      expect(code.value, 0);
      expect(
        fixture.output.single,
        '{"version":"2.0.0","build":1,"versionCode":1120000001,'
        '"tag":"2.0.0"}',
      );
    });
  });

  group('setting a version', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.version(arguments: ['2.1.0', '--build', '3']);

      expect(code.value, 0);
    });

    test('rewrites app/pubspec.yaml', () async {
      final fixture = _Fixture();

      await fixture.version(arguments: ['2.1.0', '--build', '3']);

      expect(
        fixture.files[appPubspecPath],
        contains('version: 2.1.0+1120100003'),
      );
    });

    test('prints the new tag', () async {
      final fixture = _Fixture();

      await fixture.version(arguments: ['2.1.0', '--build', '3']);

      expect(fixture.output.single, contains('tag 2.1.0-b3'));
    });
  });

  group('--bump', () {
    test('derives from the current version', () async {
      final fixture = _Fixture();

      final code = await fixture.version(arguments: ['--bump', 'patch']);

      expect(code.value, 0);
      expect(
        fixture.files[appPubspecPath],
        contains('version: 2.0.1+1120001001'),
      );
    });
  });

  group('--github-output', () {
    test('appends the four keys', () async {
      final fixture = _Fixture();

      final code = await fixture.version(arguments: ['--github-output']);

      expect(code.value, 0);
      expect(
        fixture.files['/tmp/out'],
        'version=2.0.0\nbuild=1\nversion_code=1120000001\ntag=2.0.0\n',
      );
    });
  });

  group('invalid input', () {
    test('is a usage error', () async {
      final fixture = _Fixture();

      final code = await fixture.version(arguments: ['2.0']);

      expect(code.value, 64);
    });

    test('explains the expected format', () async {
      final fixture = _Fixture();

      await fixture.version(arguments: ['2.0']);

      expect(fixture.errors.single, contains('is not x.y.z'));
    });
  });
}

final class _Fixture {
  _Fixture();

  final ConsoleMimic _console = ConsoleMimic();
  final FileSystemMimic _files = FileSystemMimic(
    files: {
      appPubspecPath: aPubspec(name: 'na_app', version: '2.0.0+1120000001'),
    },
  );

  List<String> get output => _console.outLines;

  List<String> get errors => _console.errLines;

  Map<String, String> get files => _files.texts;

  Future<ExitCode> version({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      environment: const {'GITHUB_OUTPUT': '/tmp/out'},
    ),
    arguments: ['release', 'version', ...arguments],
  );
}
