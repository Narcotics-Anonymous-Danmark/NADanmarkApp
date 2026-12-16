@Tags(['unit'])
library;

import 'package:na_cli/src/cli_context.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:na_cli/src/process/exit_code.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/file_system_mimic.dart';
import '../support/process_runner_mimic.dart';
import '../support/run_cli.dart';
import '../support/simple_mimics.dart';

void main() {
  group('bootstrap --dry-run', () {
    test('succeeds', () async {
      final fixture = _Fixture();

      final code = await fixture.bootstrapDryRun();

      expect(code.value, 0);
    });

    test('only runs checks', () async {
      final fixture = _Fixture();

      await fixture.bootstrapDryRun();

      expect(fixture.passedThrough, isEmpty);
    });

    test('prints the steps it would run', () async {
      final fixture = _Fixture();

      await fixture.bootstrapDryRun();

      expect(fixture.stepsToRun, isNotEmpty);
    });

    test('plans the AVD', () async {
      final fixture = _Fixture();

      await fixture.bootstrapDryRun();

      expect(fixture.output, contains(contains('AVD na_avd')));
    });

    test('plans the Android precache', () async {
      final fixture = _Fixture();

      await fixture.bootstrapDryRun();

      expect(
        fixture.output,
        contains(contains('flutter precache --android')),
      );
    });

    test('leaves Xcode alone on linux', () async {
      final fixture = _Fixture();

      await fixture.bootstrapDryRun();

      expect(fixture.output, isNot(contains(contains('Xcode'))));
    });

    test('warns about exhausted inotify limits and continues', () async {
      final fixture = _Fixture(inotifyUsage: _InotifyUsage.exhausted);

      await fixture.bootstrapDryRun();

      expect(
        fixture.errors.single,
        contains('sudo sysctl -w fs.inotify.max_user_instances=1024'),
      );
    });

    test('cmdline-tools is needed until cmdline-tools/latest exists', () async {
      final fixture = _Fixture(
        limits: _Limits.raised,
        sdk: _Sdk.legacyCmdlineTools,
      );

      await fixture.bootstrapDryRun();

      expect(
        fixture.output,
        contains(startsWith('[run]  Android cmdline-tools 19.0 (build 1)')),
      );
    });
  });

  group('doctor with exhausted inotify limits', () {
    test('exits 1', () async {
      final fixture = _Fixture.inotifyBlocked();

      final code = await fixture.doctor();

      expect(code.value, 1);
    });

    test('runs flutter doctor', () async {
      final fixture = _Fixture.inotifyBlocked();

      await fixture.doctor();

      expect(fixture.passedThrough, ['flutter doctor -v']);
    });

    test('reports the inotify blocker in the table', () async {
      final fixture = _Fixture.inotifyBlocked();

      await fixture.doctor();

      expect(fixture.output.last, contains('inotify limits'));
      expect(fixture.output.last, contains('blocker'));
    });
  });

  group('doctor on a healthy linux host', () {
    test('only misses the always-run steps', () async {
      final fixture = _Fixture.healthy();

      await fixture.doctor();

      expect(fixture.missing, ['na gen all', 'flutter precache --android']);
    });

    test('exits 1 for the always-run steps', () async {
      final fixture = _Fixture.healthy();

      final code = await fixture.doctor();

      expect(code.value, 1);
    });
  });

  group('doctor with other tool versions', () {
    test('lists the pinned Flutter and JDK as missing', () async {
      final fixture = _Fixture(
        responses: [
          whenRun(
            match: 'flutter --version --machine',
            stdout: '{"frameworkVersion":"3.40.0"}',
          ),
          whenRun(match: 'java -version', stdout: 'openjdk version "21.0.1"'),
        ],
      );

      await fixture.doctor();

      expect(
        fixture.missing,
        containsAll(['Flutter 3.41.3 (.fvmrc)', 'JDK 17']),
      );
    });
  });
}

enum _InotifyUsage { low, exhausted }

enum _Limits { stock, raised }

enum _Sdk { absent, installed, legacyCmdlineTools }

final class _Fixture {
  factory _Fixture({
    _InotifyUsage inotifyUsage = _InotifyUsage.low,
    _Limits limits = _Limits.stock,
    _Sdk sdk = _Sdk.absent,
    List<ScriptedResponse> responses = const [],
  }) {
    final files = FileSystemMimic(
      files: {
        '$testRoot/tool/toolchain.env': [
          'ANDROID_CMDLINE_TOOLS_VERSION=1',
          'ANDROID_CMDLINE_TOOLS_PACKAGE=19.0',
          'ANDROID_PLATFORM=android-35',
          'ANDROID_BUILD_TOOLS=35.0.0',
          'ANDROID_SYSTEM_IMAGE=system-images;android-35;google_apis;x86_64',
          'ANDROID_AVD_NAME=na_avd',
          'ANDROID_AVD_DEVICE=pixel_6',
          'XCODE_MINIMUM_MAJOR=16',
          'PATROL_CLI_VERSION=4.7.0',
          'JAVA_VERSION=17',
        ].join('\n'),
        '$testRoot/.fvmrc': '{"flutter": "3.41.3"}',
        ..._limitFiles(limits: limits),
        for (final path in _sdkFiles(sdk: sdk)) path.value: '',
      },
    );
    return _Fixture._(
      files: files,
      runner: ProcessRunnerMimic(
        responses: [
          whenRun(
            match: 'bash -c find',
            stdout: switch (inotifyUsage) {
              _InotifyUsage.low => '10\n',
              _InotifyUsage.exhausted => '120\n',
            },
          ),
          ...responses,
        ],
      ),
    );
  }

  factory _Fixture.inotifyBlocked() => _Fixture(
    inotifyUsage: _InotifyUsage.exhausted,
    responses: [whenMissing(match: 'which patrol')],
  );

  factory _Fixture.healthy() => _Fixture(
    limits: _Limits.raised,
    sdk: _Sdk.installed,
    responses: [
      whenRun(
        match: '/home/tester/Android/Sdk/emulator/emulator -list-avds',
        stdout: 'na_avd\n',
      ),
      whenRun(
        match: 'flutter config --machine',
        stdout: '{"android-sdk":"/home/tester/Android/Sdk"}',
      ),
      whenRun(match: 'patrol --version', stdout: 'patrol_cli v4.7.0'),
      whenRun(
        match: 'flutter --version --machine',
        stdout: '{"frameworkVersion":"3.41.3"}',
      ),
      whenRun(
        match: 'java -version',
        stdout: 'openjdk version "17.0.20" 2026-07-21',
      ),
    ],
  );

  _Fixture._({
    required FileSystemMimic files,
    required ProcessRunnerMimic runner,
  }) : _files = files,
       _runner = runner;

  final FileSystemMimic _files;
  final ProcessRunnerMimic _runner;
  final ConsoleMimic _console = ConsoleMimic();

  List<String> get output => _console.outLines;

  List<String> get errors => _console.errLines;

  List<String> get passedThrough => _runner.passedThroughDisplays;

  Iterable<String> get stepsToRun =>
      output.where((final line) => line.startsWith('[run]'));

  Iterable<String> get missing => output
      .where((final line) => line.startsWith('[MISS]'))
      .map((final line) => line.substring(7));

  Future<ExitCode> bootstrapDryRun() =>
      runCli(context: _context, arguments: const ['bootstrap', '--dry-run']);

  Future<ExitCode> doctor() =>
      runCli(context: _context, arguments: const ['doctor']);

  CliContext get _context =>
      aContext(files: _files, console: _console, processes: _runner);

  static Map<String, String> _limitFiles({required _Limits limits}) =>
      switch (limits) {
        _Limits.stock => const {
          '/proc/sys/fs/inotify/max_user_instances': '128\n',
          '/proc/sys/fs/inotify/max_user_watches': '65536\n',
        },
        _Limits.raised => const {
          '/proc/sys/fs/inotify/max_user_instances': '1024\n',
          '/proc/sys/fs/inotify/max_user_watches': '1048576\n',
        },
      };

  static List<FilePath> _sdkFiles({required _Sdk sdk}) => switch (sdk) {
    _Sdk.absent => const [],
    _Sdk.installed => const [
      FilePath('/home/tester/Android/Sdk/cmdline-tools/latest/bin/sdkmanager'),
      FilePath('/home/tester/Android/Sdk/licenses/android-sdk-license'),
      FilePath('/home/tester/Android/Sdk/platform-tools/adb'),
      FilePath('/home/tester/Android/Sdk/platforms/android-35/x'),
      FilePath('/home/tester/Android/Sdk/build-tools/35.0.0/x'),
      FilePath('/home/tester/Android/Sdk/emulator/emulator'),
      FilePath(
        '/home/tester/Android/Sdk/system-images/android-35/google_apis/'
        'x86_64/x',
      ),
      FilePath('/repo/.git/hooks/pre-commit'),
      FilePath('/repo/.dart_tool/package_config.json'),
    ],
    _Sdk.legacyCmdlineTools => const [
      FilePath('/home/tester/Android/Sdk/cmdline-tools/tools/bin/sdkmanager'),
    ],
  };
}
