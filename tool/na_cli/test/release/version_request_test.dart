@Tags(['unit'])
library;

import 'package:na_cli/src/boundary/option_value.dart';
import 'package:na_cli/src/release/version.dart';
import 'package:na_cli/src/release/version_request.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('resolving', () {
    test('keeps the current version when nothing is requested', () {
      final fixture = _Fixture();

      final resolved = fixture.resolve(current: anAppVersion(build: 3));

      expect(
        resolved,
        isA<VersionResolved>().having(
          (final resolved) => resolved.version,
          'version',
          anAppVersion(build: 3),
        ),
      );
    });

    test('sets an explicit version with build 1 by default', () {
      final fixture = _Fixture(version: const OptionGiven(value: '2.3.4'));

      final resolved = fixture.resolve(current: anAppVersion());

      expect(
        resolved,
        isA<VersionResolved>().having(
          (final resolved) => resolved.version,
          'version',
          anAppVersion(minor: 3, patch: 4),
        ),
      );
    });

    test('honours --build', () {
      final fixture = _Fixture(
        version: const OptionGiven(value: '2.3.4'),
        build: const OptionGiven(value: '9'),
      );

      final resolved = fixture.resolve(current: anAppVersion());

      expect(
        resolved,
        isA<VersionResolved>().having(
          (final resolved) => resolved.version.build.value,
          'build',
          9,
        ),
      );
    });

    test('bumps from the current version', () {
      final fixture = _Fixture(bump: const OptionGiven(value: 'minor'));

      final resolved = fixture.resolve(current: anAppVersion(build: 5));

      expect(
        resolved,
        isA<VersionResolved>().having(
          (final resolved) => resolved.version,
          'version',
          anAppVersion(minor: 1),
        ),
      );
    });
  });

  group('rejecting', () {
    test('rejects version and bump together', () {
      final fixture = _Fixture(
        version: const OptionGiven(value: '2.0.0'),
        bump: const OptionGiven(value: 'patch'),
      );

      final resolved = fixture.resolve(current: anAppVersion());

      expect(resolved, isA<VersionRequestRejected>());
    });

    test('rejects --build alone', () {
      final fixture = _Fixture(build: const OptionGiven(value: '2'));

      final resolved = fixture.resolve(current: anAppVersion());

      expect(resolved, isA<VersionRequestRejected>());
    });

    test('rejects an invalid build', () {
      final fixture = _Fixture(
        version: const OptionGiven(value: '2.0.0'),
        build: const OptionGiven(value: '1000'),
      );

      final resolved = fixture.resolve(current: anAppVersion());

      expect(resolved, isA<VersionRequestRejected>());
    });
  });
}

final class _Fixture {
  _Fixture({
    OptionValue version = const OptionOmitted(),
    OptionValue bump = const OptionOmitted(),
    OptionValue build = const OptionOmitted(),
  }) : _request = VersionRequest.from(
         positional: version,
         bump: bump,
         build: build,
       );

  final VersionRequest _request;

  VersionResolution resolve({required AppVersion current}) =>
      _request.resolve(current: current);
}
