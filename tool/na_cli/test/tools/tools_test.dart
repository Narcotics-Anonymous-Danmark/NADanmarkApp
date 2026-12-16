@Tags(['unit'])
library;

import 'package:na_cli/src/boundary/option_value.dart';
import 'package:na_cli/src/publish/publish_guard.dart';
import 'package:na_cli/src/text/console_table.dart';
import 'package:na_cli/src/tools/env_file.dart';
import 'package:na_cli/src/tools/toolchain_settings.dart';
import 'package:na_cli/src/workspace/workspace_members.dart';
import 'package:test/test.dart';

import '../support/a_context.dart';
import '../support/builders.dart';
import '../support/file_system_mimic.dart';
import '../support/simple_mimics.dart';

void main() {
  group('env file', () {
    test('parser handles quotes and comments', () {
      final values = const EnvFile().parse(
        text: '# comment\nA=1\nB="two words"\nC=\'x\'\nBROKEN\n',
      );

      expect(values, {'A': '1', 'B': 'two words', 'C': 'x'});
    });
  });

  group('toolchain settings', () {
    test('prefer the environment over the file for the AVD', () {
      final fixture = _Fixture(layout: _Layout.fileAndEnvironment);

      expect(fixture.settings.avdName, 'env_avd');
    });

    test('read the Patrol version from the file', () {
      final fixture = _Fixture(layout: _Layout.fileAndEnvironment);

      expect(fixture.settings.patrolCliVersion, '4.7.0');
    });

    test('find the sdkmanager under the environment SDK', () {
      final fixture = _Fixture(layout: _Layout.fileAndEnvironment);

      expect(
        fixture.settings.sdkManager.value,
        '/sdk/cmdline-tools/latest/bin/sdkmanager',
      );
    });

    test('android home falls back to ~/Android/Sdk', () {
      final fixture = _Fixture(layout: _Layout.bare);

      expect(fixture.settings.androidHome.value, '/home/tester/Android/Sdk');
    });

    test('sdkmanager is found under a legacy cmdline-tools folder', () {
      final fixture = _Fixture(layout: _Layout.legacyCmdlineTools);

      expect(
        fixture.settings.sdkManager.value,
        '/sdk/cmdline-tools/tools/bin/sdkmanager',
      );
    });

    test('avdmanager is found under a legacy cmdline-tools folder', () {
      final fixture = _Fixture(layout: _Layout.legacyCmdlineTools);

      expect(
        fixture.settings.avdManager.value,
        '/sdk/cmdline-tools/tools/bin/avdmanager',
      );
    });

    test('sdkmanager prefers the latest cmdline-tools folder', () {
      final fixture = _Fixture(layout: _Layout.bothCmdlineTools);

      expect(
        fixture.settings.sdkManager.value,
        '/sdk/cmdline-tools/latest/bin/sdkmanager',
      );
    });

    test('the flutter pin comes from .fvmrc', () {
      final fixture = _Fixture(layout: _Layout.fvmPinned);

      expect(fixture.settings.flutterVersion, '3.41.3');
    });

    test('the flutter pin is empty without .fvmrc', () {
      final fixture = _Fixture(layout: _Layout.bare);

      expect(fixture.settings.flutterVersion, '');
    });
  });

  group('workspace members', () {
    test('come from the root pubspec', () {
      const members = WorkspaceMembers();

      expect(members.memberDirectories(rootPubspecText: aRootPubspec()), [
        'app',
        'packages/core/na_kernel',
      ]);
    });

    test('are empty without a workspace section', () {
      const members = WorkspaceMembers();

      expect(members.memberDirectories(rootPubspecText: 'name: x'), isEmpty);
    });
  });

  group('publish guard', () {
    test('withholds consent without CI or --yes', () {
      final consent = const PublishGuard().consent(
        environment: const EnvironmentMimic(),
        yes: FlagState.off,
      );

      expect(consent, PublishConsent.withheld);
    });

    test('grants consent on CI', () {
      final consent = const PublishGuard().consent(
        environment: const EnvironmentMimic(values: {'CI': 'true'}),
        yes: FlagState.off,
      );

      expect(consent, PublishConsent.granted);
    });

    test('grants consent with --yes', () {
      final consent = const PublishGuard().consent(
        environment: const EnvironmentMimic(),
        yes: FlagState.on,
      );

      expect(consent, PublishConsent.granted);
    });
  });

  group('console table', () {
    test('pads columns', () {
      final text = const ConsoleTable(
        headers: ['A', 'Bee'],
        rows: [
          ['xx', 'y'],
        ],
      ).render();

      expect(text, 'A   Bee\n--  ---\nxx  y');
    });
  });
}

enum _Layout {
  bare,
  fileAndEnvironment,
  legacyCmdlineTools,
  bothCmdlineTools,
  fvmPinned,
}

final class _Fixture {
  factory _Fixture({required _Layout layout}) => _Fixture._(
    settings: ToolchainSettings.load(
      context: switch (layout) {
        _Layout.bare => aContext(),
        _Layout.fileAndEnvironment => aContext(
          files: FileSystemMimic(
            files: {
              '$testRoot/tool/toolchain.env':
                  'ANDROID_AVD_NAME=file_avd\nPATROL_CLI_VERSION=4.7.0\n',
            },
          ),
          environment: const {
            'ANDROID_AVD_NAME': 'env_avd',
            'ANDROID_HOME': '/sdk',
          },
        ),
        _Layout.legacyCmdlineTools => aContext(
          environment: const {'ANDROID_HOME': '/sdk'},
          files: FileSystemMimic(
            files: {'/sdk/cmdline-tools/tools/bin/sdkmanager': ''},
          ),
        ),
        _Layout.bothCmdlineTools => aContext(
          environment: const {'ANDROID_HOME': '/sdk'},
          files: FileSystemMimic(
            files: {
              '/sdk/cmdline-tools/tools/bin/sdkmanager': '',
              '/sdk/cmdline-tools/latest/bin/sdkmanager': '',
            },
          ),
        ),
        _Layout.fvmPinned => aContext(
          files: FileSystemMimic(
            files: {'$testRoot/.fvmrc': '{"flutter": "3.41.3"}'},
          ),
        ),
      },
    ),
  );

  const _Fixture._({required this.settings});

  final ToolchainSettings settings;
}
