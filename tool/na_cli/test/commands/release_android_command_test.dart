@Tags(['unit'])
library;

import 'dart:convert';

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
  group('check', () {
    test('exits 1 on blockers', () async {
      final fixture = _Fixture.unprepared();

      final code = await fixture.release(arguments: ['check', 'android']);

      expect(code.value, 1);
    });

    test('lists every blocker', () async {
      final fixture = _Fixture.unprepared();

      await fixture.release(arguments: ['check', 'android']);

      expect(fixture.errors.single, contains('git worktree is dirty'));
      expect(fixture.errors.single, contains('ANDROID_KEYSTORE_BASE64'));
      expect(fixture.errors.single, contains('keytool is not on PATH'));
    });
  });

  group('android --dry-run', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.release(arguments: ['android', '--dry-run']);

      expect(code.value, 0);
    });

    test('does not build', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--dry-run']);

      expect(fixture.passedThrough, isEmpty);
    });

    test('prints the output it would write', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--dry-run']);

      expect(
        fixture.output.last,
        'dry-run: would write /repo/dist/nadanmark-2.0.0-1.aab',
      );
    });

    test('prints the build it would run', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--dry-run']);

      expect(
        fixture.output[fixture.output.length - 2],
        contains(
          'flutter build appbundle --release '
          '--dart-define-from-file=../env/release.json '
          '--build-name 2.0.0 --build-number 1120000001',
        ),
      );
    });
  });

  group('android', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.release(
        arguments: ['android', '--output', 'out'],
      );

      expect(code.value, 0);
    });

    test('builds in the app folder', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--output', 'out']);

      expect(fixture.passedThrough.single.workingDirectory.value, '/repo/app');
    });

    test('builds with the maps key and the key properties', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--output', 'out']);

      expect(fixture.passedThrough.single.environment, {
        'GOOGLE_MAPS_API_KEY': 'maps-key',
        'NA_KEY_PROPERTIES': '/repo/.na-release/key.properties',
      });
    });

    test('verifies the keystore', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--output', 'out']);

      expect(
        fixture.commands.where((final c) => c.startsWith('keytool -list')),
        [_keytoolList],
      );
    });

    test('copies the bundle to the output folder', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--output', 'out']);

      expect(fixture.files['/repo/out/nadanmark-2.0.0-1.aab'], 'AAB');
    });

    test('cleans up the release secrets', () async {
      final fixture = _Fixture();

      await fixture.release(arguments: ['android', '--output', 'out']);

      expect(fixture.deleted, contains('/repo/.na-release'));
      expect(
        fixture.files.keys.where((k) => k.startsWith('/repo/.na-release')),
        isEmpty,
      );
    });

    test('ANDROID_KEY_ALIAS overrides the conventional alias', () async {
      final fixture = _Fixture(secrets: _Secrets.withKeyAlias);

      final code = await fixture.release(arguments: ['android']);

      expect(code.value, 0);
      expect(fixture.commands, contains(endsWith('-alias other')));
    });
  });

  group('a failed jarsigner verification', () {
    test('fails the release', () async {
      final fixture = _Fixture(jarsigner: _Jarsigner.rejects);

      final code = await fixture.release(arguments: ['android']);

      expect(code.value, 1);
      expect(fixture.errors.single, contains('jar verified'));
    });

    test('still cleans up', () async {
      final fixture = _Fixture(jarsigner: _Jarsigner.rejects);

      await fixture.release(arguments: ['android']);

      expect(fixture.deleted, contains('/repo/.na-release'));
    });
  });
}

const String _keytoolList =
    'keytool -list -keystore /repo/.na-release/upload.keystore '
    '-storepass store-pw -alias nadanmarkapp';

enum _Jarsigner { verifies, rejects }

enum _Secrets { none, provided, withKeyAlias }

final class _Fixture {
  factory _Fixture({
    _Jarsigner jarsigner = _Jarsigner.verifies,
    _Secrets secrets = _Secrets.provided,
  }) => _Fixture._(
    secrets: secrets,
    runner: ProcessRunnerMimic(
      responses: [
        whenRun(match: 'git status --porcelain'),
        whenRun(match: 'which keytool', stdout: '/usr/bin/keytool'),
        whenRun(match: 'which jarsigner', stdout: '/usr/bin/jarsigner'),
        whenMissing(match: 'which xcodebuild'),
        whenMissing(match: 'which security'),
        whenMissing(match: 'which xcrun'),
        whenRun(
          match: 'jarsigner -verify',
          stdout: switch (jarsigner) {
            _Jarsigner.verifies => 'jar verified.',
            _Jarsigner.rejects => 'jar is unsigned.',
          },
        ),
      ],
    ),
  );

  factory _Fixture.unprepared() => _Fixture._(
    secrets: _Secrets.none,
    runner: ProcessRunnerMimic(
      responses: [
        whenRun(match: 'git status --porcelain', stdout: ' M file'),
        whenMissing(match: 'which'),
      ],
    ),
  );

  _Fixture._({required _Secrets secrets, required ProcessRunnerMimic runner})
    : _secrets = secrets,
      _runner = runner;

  final _Secrets _secrets;
  final ProcessRunnerMimic _runner;
  final ConsoleMimic _console = ConsoleMimic();
  final FileSystemMimic _files = FileSystemMimic(
    files: {
      appPubspecPath: aPubspec(name: 'na_app', version: '2.0.0+1120000001'),
      '/repo/env/release.json': jsonEncode({
        'NA_API_BASIC_AUTH': 'u:p',
        'GOOGLE_MAPS_API_KEY': 'maps-key',
      }),
      '/repo/app/build/app/outputs/bundle/release/app-release.aab': 'AAB',
    },
  );

  static const Map<String, String> _provided = {
    'ANDROID_KEYSTORE_BASE64': 'a2V5c3RvcmU=',
    'ANDROID_KEYSTORE_PASSWORD': 'store-pw',
    'ANDROID_KEY_PASSWORD': 'key-pw',
  };

  List<String> get output => _console.outLines;

  List<String> get errors => _console.errLines;

  List<CommandLine> get passedThrough => _runner.passedThrough;

  List<String> get commands => _runner.displays;

  Map<String, String> get files => _files.texts;

  List<String> get deleted => _files.deleted;

  Future<ExitCode> release({required List<String> arguments}) => runCli(
    context: aContext(
      files: _files,
      console: _console,
      processes: _runner,
      environment: switch (_secrets) {
        _Secrets.none => const {},
        _Secrets.provided => _provided,
        _Secrets.withKeyAlias => {..._provided, 'ANDROID_KEY_ALIAS': 'other'},
      },
    ),
    arguments: ['release', ...arguments],
  );
}
