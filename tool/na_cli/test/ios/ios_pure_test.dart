@Tags(['unit'])
library;

import 'package:na_cli/src/android/key_alias.dart';
import 'package:na_cli/src/android/key_properties.dart';
import 'package:na_cli/src/env/dart_defines.dart';
import 'package:na_cli/src/fs/file_path.dart';
import 'package:na_cli/src/ios/export_options.dart';
import 'package:na_cli/src/ios/ipa_verification.dart';
import 'package:na_cli/src/ios/secrets_xcconfig.dart';
import 'package:na_cli/src/ios/signing_identities.dart';
import 'package:na_cli/src/testflight/build_processing.dart';
import 'package:test/test.dart';

import '../support/builders.dart';

void main() {
  group('signing identities', () {
    test('finds an Apple Distribution identity in the security listing', () {
      final found = const SigningIdentities().distributionIdentity(
        listing: '''
  1) ABCDEF0123456789 "Apple Development: Someone (ABC)"
  2) 0123456789ABCDEF "Apple Distribution: NA Danmark (TEAM123456)"
     2 valid identities found
''',
      );

      expect(
        found,
        isA<IdentityFound>().having(
          (final found) => found.identity,
          'identity',
          const SigningIdentity('Apple Distribution: NA Danmark (TEAM123456)'),
        ),
      );
    });

    test('misses the identity in an empty listing', () {
      expect(
        const SigningIdentities().distributionIdentity(
          listing: '0 valid identities',
        ),
        isA<IdentityMissing>(),
      );
    });
  });

  group('ipa verification', () {
    test('accepts matching versions and a signature', () {
      const facts = IpaFacts(
        shortVersion: '2.0.0\n',
        bundleVersion: '1\n',
        codeResourcesPresent: CodeResources.present,
      );

      expect(
        const IpaVerification().problems(
          facts: facts,
          expected: anAppVersion(),
        ),
        isEmpty,
      );
    });

    test('reports versions and signature that differ', () {
      const facts = IpaFacts(
        shortVersion: '1.9.0',
        bundleVersion: '2',
        codeResourcesPresent: CodeResources.missing,
      );

      expect(
        const IpaVerification().problems(
          facts: facts,
          expected: anAppVersion(),
        ),
        hasLength(3),
      );
    });
  });

  group('secrets xcconfig', () {
    test('only carries the maps key', () {
      final text = const SecretsXcconfig().render(
        defines: const {
          'GOOGLE_MAPS_API_KEY': 'abc',
          'NA_API_BASIC_AUTH': 'u:p',
        },
      );

      expect(text, 'GOOGLE_MAPS_API_KEY = abc\n');
    });
  });

  group('key.properties', () {
    test('renders the four keys with the conventional alias', () {
      const properties = KeyProperties(
        storeFile: FilePath('/repo/.na-release/upload.keystore'),
        storePassword: 'sp',
        keyAlias: ConventionalAlias(),
        keyPassword: 'kp',
      );

      expect(
        properties.render(),
        'storeFile=/repo/.na-release/upload.keystore\nstorePassword=sp\n'
        'keyAlias=nadanmarkapp\nkeyPassword=kp\n',
      );
    });

    test('a provided alias keeps its value', () {
      expect(const ProvidedAlias(alias: 'x').value, 'x');
    });
  });

  group('dart defines', () {
    test('expose the maps key to child processes', () {
      expect(_defines.childEnvironment, {'GOOGLE_MAPS_API_KEY': 'k'});
    });

    test('report blank and absent keys as missing', () {
      expect(
        _defines.missingNonEmpty(keys: const ['NA_API_BASIC_AUTH', 'X']),
        ['NA_API_BASIC_AUTH', 'X'],
      );
    });

    test('reject a JSON list', () {
      expect(DartDefines.parse(json: '[]'), isA<DartDefinesRejected>());
    });
  });

  group('build processing states', () {
    test('VALID is valid', () {
      expect(
        BuildProcessing.fromState(buildId: '1', state: 'VALID'),
        isA<BuildValid>(),
      );
    });

    test('INVALID is rejected', () {
      expect(
        BuildProcessing.fromState(buildId: '1', state: 'INVALID'),
        isA<BuildRejected>(),
      );
    });

    test('FAILED is rejected', () {
      expect(
        BuildProcessing.fromState(buildId: '1', state: 'FAILED'),
        isA<BuildRejected>(),
      );
    });

    test('PROCESSING is still processing', () {
      expect(
        BuildProcessing.fromState(buildId: '1', state: 'PROCESSING'),
        isA<BuildStillProcessing>(),
      );
    });
  });
}

final DartDefines _defines = switch (DartDefines.parse(
  json: '{"GOOGLE_MAPS_API_KEY":"k","NA_API_BASIC_AUTH":" "}',
)) {
  DartDefinesParsed(:final defines) => defines,
  DartDefinesRejected(:final reason) => throw StateError(reason),
};
