@Tags(['unit'])
library;

import 'package:na_cli/src/env/dart_defines.dart';
import 'package:na_cli/src/host/host_os.dart';
import 'package:na_cli/src/release/release_blockers.dart';
import 'package:na_cli/src/release/release_platform.dart';
import 'package:na_cli/src/release/version.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('android', () {
    test('a ready android release has no blockers', () {
      final fixture = _Fixture();

      final found = fixture.collect(platforms: const [ReleasePlatform.android]);

      expect(found, isEmpty);
    });

    test('collects every blocker instead of stopping at the first', () {
      final fixture = _Fixture(
        worktree: WorktreeState.dirty,
        defines: _Defines.blank,
        prepared: _Prepared.nothing,
      );

      final found = fixture.collect(platforms: const [ReleasePlatform.android]);

      expect(found, hasLength(1 + 2 + 3 + 2));
    });

    test('--allow-dirty waives the clean worktree requirement', () {
      final fixture = _Fixture(
        worktree: WorktreeState.dirty,
        policy: DirtyPolicy.allow,
      );

      final found = fixture.collect(platforms: const [ReleasePlatform.android]);

      expect(found, isEmpty);
    });
  });

  group('ios', () {
    test('needs macOS first', () {
      final fixture = _Fixture(prepared: _Prepared.nothing);

      final found = fixture.collect(platforms: const [ReleasePlatform.ios]);

      expect(found.first, 'ios releases need macOS');
    });

    test('needs macOS, xcodebuild and the App Store secrets', () {
      final fixture = _Fixture(prepared: _Prepared.nothing);

      final found = fixture.collect(platforms: const [ReleasePlatform.ios]);

      expect(found, hasLength(1 + ReleaseBlockers.iosSecrets.length + 1));
    });
  });

  group('unreadable inputs', () {
    test('a missing release.json is one blocker', () {
      final fixture = _Fixture.unreadable();

      final found = fixture.collect(platforms: const []);

      expect(found, [
        'env/release.json: file missing',
        'app/pubspec.yaml: no version',
      ]);
    });
  });
}

enum _Defines { filled, blank }

enum _Prepared { android, nothing }

final class _Fixture {
  factory _Fixture({
    WorktreeState worktree = WorktreeState.clean,
    DirtyPolicy policy = DirtyPolicy.forbid,
    _Defines defines = _Defines.filled,
    _Prepared prepared = _Prepared.android,
  }) => _Fixture._(
    facts: ReleaseFacts(
      worktree: worktree,
      dirtyPolicy: policy,
      defines: ReleaseDefinesLoaded(
        defines: DartDefines(
          values: switch (defines) {
            _Defines.filled => const {
              'NA_API_BASIC_AUTH': 'u:p',
              'GOOGLE_MAPS_API_KEY': 'key',
            },
            _Defines.blank => const {
              'NA_API_BASIC_AUTH': '',
              'GOOGLE_MAPS_API_KEY': '',
            },
          },
        ),
      ),
      pubspecVersion: AppVersionParsed(version: anAppVersion()),
      environment: switch (prepared) {
        _Prepared.android => const {
          'ANDROID_KEYSTORE_BASE64': 'a',
          'ANDROID_KEYSTORE_PASSWORD': 'b',
          'ANDROID_KEY_PASSWORD': 'c',
        },
        _Prepared.nothing => const {},
      },
      toolsOnPath: switch (prepared) {
        _Prepared.android => const {'keytool', 'jarsigner'},
        _Prepared.nothing => const {},
      },
      hostOs: HostOs.linux,
    ),
  );

  factory _Fixture.unreadable() => const _Fixture._(
    facts: ReleaseFacts(
      worktree: WorktreeState.clean,
      dirtyPolicy: DirtyPolicy.forbid,
      defines: ReleaseDefinesUnavailable(reason: 'file missing'),
      pubspecVersion: AppVersionUnparseable(reason: 'no version'),
      environment: {},
      toolsOnPath: {},
      hostOs: HostOs.linux,
    ),
  );

  const _Fixture._({required ReleaseFacts facts}) : _facts = facts;

  final ReleaseFacts _facts;

  List<String> collect({required List<ReleasePlatform> platforms}) =>
      const ReleaseBlockers().collect(facts: _facts, platforms: platforms);
}
