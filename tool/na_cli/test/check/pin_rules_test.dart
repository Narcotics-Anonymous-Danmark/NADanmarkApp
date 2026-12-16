@Tags(['unit'])
library;

import 'package:na_cli/src/check/package_manifest.dart';
import 'package:na_cli/src/check/pin_rules.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('pinned sources', () {
    test('exact versions, path and sdk dependencies pass', () {
      final fixture = _Fixture(
        pubspec: _Pubspec(
          [
            'name: na_kernel',
            'version: 0.0.0',
            'dependencies:',
            '  meta: 1.17.0',
            '  dio: 5.11.1+2',
            '  flutter:',
            '    sdk: flutter',
            '  na_ports:',
            '    path: ../na_ports',
            '',
          ].join('\n'),
        ),
      );

      expect(fixture.reasons, isEmpty);
    });
  });

  group('unpinned sources', () {
    test('ranges are rejected in both sections', () {
      final fixture = _Fixture(
        pubspec: _Pubspec(
          aPubspec(
            version: '0.0.0',
            dependencies: ['meta'],
            devDependencies: ['test'],
            constraint: '^1.0.0',
          ),
        ),
      );

      expect(fixture.reasons, [
        'meta is not pinned to an exact version ("^1.0.0")',
        'test is not pinned to an exact version ("^1.0.0")',
      ]);
    });

    test('any is rejected', () {
      final fixture = _Fixture(
        pubspec: _Pubspec(
          aPubspec(
            version: '0.0.0',
            dependencies: ['meta'],
            constraint: 'any',
          ),
        ),
      );

      expect(fixture.reasons, [
        'meta is not pinned to an exact version ("any")',
      ]);
    });

    test('a git or hosted map source is not a pin', () {
      final fixture = _Fixture(
        pubspec: _Pubspec(
          [
            'name: na_kernel',
            'version: 0.0.0',
            'dependencies:',
            '  thing:',
            '    git: https://example.com/thing.git',
            '',
          ].join('\n'),
        ),
      );

      expect(fixture.reasons, [
        'thing is not pinned to an exact version ("source:git")',
      ]);
    });
  });

  group('package versions', () {
    test('internal packages must be version 0.0.0', () {
      final fixture = _Fixture(pubspec: _Pubspec(aPubspec(version: '0.1.0')));

      expect(fixture.reasons, [
        'version is "0.1.0"; internal packages are 0.0.0',
      ]);
    });

    test('the app may have a real version', () {
      final fixture = _Fixture(
        pubspec: _Pubspec(aPubspec(name: 'na_app', version: '2.0.0+1')),
      );

      expect(fixture.reasons, isEmpty);
    });
  });
}

extension type const _Pubspec(String value) {}

final class _Fixture {
  factory _Fixture({required _Pubspec pubspec}) => _Fixture._(
    manifest: switch (PackageManifest.parse(
      pubspecText: pubspec.value,
      lockFile: LockFilePresence.absent,
    )) {
      PackageManifestParsed(:final manifest) => manifest,
      PackageManifestRejected(:final reason) => throw StateError(reason),
    },
  );

  const _Fixture._({required PackageManifest manifest}) : _manifest = manifest;

  final PackageManifest _manifest;

  Iterable<String> get reasons => const PinRules()
      .violations(manifests: [_manifest])
      .map((final violation) => violation.reason);
}
