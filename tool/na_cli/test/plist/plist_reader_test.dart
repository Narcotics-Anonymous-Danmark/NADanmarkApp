@Tags(['unit'])
library;

import 'package:na_cli/src/ios/export_options.dart';
import 'package:na_cli/src/ios/provisioning_profile.dart';
import 'package:na_cli/src/plist/plist_reader.dart';
import 'package:na_cli/src/plist/plist_value.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('reading a provisioning profile plist', () {
    test('reads strings in dicts', () {
      expect(_profile.at(key: 'UUID').text, 'ABCD-1234');
    });

    test('reads arrays', () {
      expect(
        _profile.at(key: 'TeamIdentifier').index(position: 0).text,
        'TEAM123456',
      );
    });

    test('reads integers', () {
      expect(_profile.at(key: 'Version'), isA<PlistInteger>());
    });

    test('reads booleans', () {
      expect(
        _profile.at(key: 'Entitlements').at(key: 'get-task-allow'),
        const PlistBool(value: PlistTruth.no),
      );
    });

    test('reads data', () {
      expect(
        _profile.at(key: 'DeveloperCertificates').index(position: 0).text,
        'AAEC',
      );
    });

    test('reads dates', () {
      expect(_profile.at(key: 'ExpirationDate'), isA<PlistDate>());
    });

    test('an unknown key is missing', () {
      expect(_profile.at(key: 'Nope'), isA<PlistMissing>());
    });

    test('an index past the end is missing', () {
      expect(
        _profile.at(key: 'TeamIdentifier').index(position: 5),
        isA<PlistMissing>(),
      );
    });
  });

  group('strings', () {
    test('unescape xml entities', () {
      expect(_strings.at(key: 'a').text, 'x & y');
    });

    test('may be empty', () {
      expect(_strings.at(key: 'b').text, '');
    });

    test('may be self-closing', () {
      expect(_strings.at(key: 'c').text, '');
    });
  });

  group('a document without a plist element', () {
    test('yields missing', () {
      expect(_reader.read(xml: '<dict/>'), isA<PlistMissing>());
    });
  });

  group('provisioning profile', () {
    test('a matching, unexpired profile has no problems', () {
      final fixture = _Fixture();

      final problems = fixture.problems(
        team: const TeamId('TEAM123456'),
        bundle: BundleId.iosApp,
      );

      expect(problems, isEmpty);
    });

    test('reports expiry, team and bundle mismatches', () {
      final fixture = _Fixture(expiry: _Expiry.past);

      final problems = fixture.problems(
        team: const TeamId('OTHER'),
        bundle: const BundleId('dk.other.app'),
      );

      expect(problems, hasLength(3));
    });
  });

  group('export options plist', () {
    test('renders the app store connect method', () {
      expect(_exportOptions.at(key: 'method').text, 'app-store-connect');
    });

    test('renders manual signing', () {
      expect(_exportOptions.at(key: 'signingStyle').text, 'manual');
    });

    test('renders the team', () {
      expect(_exportOptions.at(key: 'teamID').text, 'TEAM123456');
    });

    test('renders the escaped profile name per bundle', () {
      expect(
        _exportOptions
            .at(key: 'provisioningProfiles')
            .at(key: 'dk.nadanmark.ios.app')
            .text,
        'NA & Friends',
      );
    });

    test('renders the signing certificate', () {
      expect(
        _exportOptions.at(key: 'signingCertificate').text,
        'Apple Distribution: NA (TEAM123456)',
      );
    });
  });
}

const PlistReader _reader = PlistReader();

final PlistValue _profile = _reader.read(xml: aProvisioningProfilePlist());

final PlistValue _strings = _reader.read(
  xml: [
    '<plist><dict><key>a</key><string>x &amp; y</string>',
    '<key>b</key><string></string><key>c</key><string/></dict></plist>',
  ].join(),
);

final PlistValue _exportOptions = _reader.read(
  xml: const ExportOptions(
    teamId: TeamId('TEAM123456'),
    bundleId: BundleId.iosApp,
    profileName: 'NA & Friends',
    signingCertificate: SigningIdentity('Apple Distribution: NA (TEAM123456)'),
  ).render(),
);

enum _Expiry { future, past }

final class _Fixture {
  _Fixture({_Expiry expiry = _Expiry.future})
    : _profile = ProvisioningProfile.fromPlist(
        plist: _reader.read(
          xml: aProvisioningProfilePlist(
            expiration: switch (expiry) {
              _Expiry.future => '2030-01-01T00:00:00Z',
              _Expiry.past => '2020-01-01T00:00:00Z',
            },
          ),
        ),
      );

  final ProvisioningProfile _profile;

  List<String> problems({required TeamId team, required BundleId bundle}) =>
      _profile.problems(
        expectedTeam: team,
        expectedBundle: bundle,
        now: DateTime.utc(2026, 9, 10),
      );
}
