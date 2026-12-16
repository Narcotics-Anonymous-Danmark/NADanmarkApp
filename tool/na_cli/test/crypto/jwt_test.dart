@Tags(['unit'])
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:na_cli/src/boundary/jwt_wire.dart';
import 'package:na_cli/src/boundary/pkcs8_key_reader.dart';
import 'package:na_cli/src/boundary/pointycastle_signer.dart';
import 'package:na_cli/src/crypto/jwt.dart';
import 'package:na_cli/src/crypto/pem_normaliser.dart';
import 'package:na_cli/src/crypto/signing_key.dart';
import 'package:pointycastle/export.dart';
import 'package:test/test.dart';

import '../support/json_shapes.dart';
import '../support/test_keys.dart';

void main() {
  group('key reading', () {
    test('parses RSA keys from PKCS#8 PEM', () {
      expect(_Fixture.keyOf(pem: _Pem.rsaPkcs8), isA<RsaSigningKey>());
    });

    test('parses EC keys from SEC1 PEM', () {
      expect(_Fixture.keyOf(pem: _Pem.ecSec1), isA<EcP256SigningKey>());
    });

    test('parses EC keys from PKCS#8 PEM', () {
      expect(_Fixture.keyOf(pem: _Pem.ecPkcs8), isA<EcP256SigningKey>());
    });

    test('reads the same EC key from SEC1 and PKCS#8', () {
      expect(
        _Fixture.ecScalarOf(pem: _Pem.ecSec1),
        _Fixture.ecScalarOf(pem: _Pem.ecPkcs8),
      );
    });

    test('rejects a PEM whose body is not a key', () {
      final bogus = PemDocument(
        kind: PemKind.privateKey,
        base64Body: base64Encode([1, 2, 3]),
      );

      expect(
        const Pkcs8KeyReader().read(pem: bogus),
        isA<SigningKeyRejected>(),
      );
    });
  });

  group('RS256', () {
    test('has an RS256 header', () {
      final fixture = _Fixture(pem: _Pem.rsaPkcs8);

      expect(fixture.header, {'alg': 'RS256', 'typ': 'JWT'});
    });

    test('carries the claims', () {
      final fixture = _Fixture(pem: _Pem.rsaPkcs8);

      expect(fixture.claims['iss'], 'ci');
    });

    test('verifies with the public key', () {
      final fixture = _Fixture(pem: _Pem.rsaPkcs8);

      expect(fixture.verification, _Verification.valid);
    });
  });

  group('ES256', () {
    test('has an ES256 header with the key id', () {
      final fixture = _Fixture(pem: _Pem.ecPkcs8);

      expect(fixture.header, {'alg': 'ES256', 'typ': 'JWT', 'kid': 'KEY1'});
    });

    test('has a 64 byte P1363 signature', () {
      final fixture = _Fixture(pem: _Pem.ecPkcs8);

      expect(fixture.signature, hasLength(64));
    });

    test('verifies with the public key', () {
      final fixture = _Fixture(pem: _Pem.ecPkcs8);

      expect(fixture.verification, _Verification.valid);
    });
  });
}

enum _Pem { rsaPkcs8, ecSec1, ecPkcs8 }

enum _Verification { valid, invalid }

extension type const _Segment(String value) {
  Uint8List get bytes => base64Url.decode(base64Url.normalize(value));

  Map<String, Object?> get json =>
      objectIn(value: jsonDecode(utf8.decode(bytes)));
}

final class _Fixture {
  factory _Fixture({required _Pem pem}) {
    final key = keyOf(pem: pem);
    return _Fixture._(
      key: key,
      token: const Jwt(signer: PointycastleSigner()).sign(
        key: key,
        hint: switch (key) {
          RsaSigningKey() => const NoKeyId(),
          EcP256SigningKey() => const KeyId(value: 'KEY1'),
        },
        claims: switch (key) {
          RsaSigningKey() => const JwtClaimsDto(iss: 'ci', aud: 'x'),
          EcP256SigningKey() => const JwtClaimsDto(aud: 'appstoreconnect-v1'),
        },
      ),
    );
  }

  const _Fixture._({required SigningKey key, required SignedJwt token})
    : _key = key,
      _token = token;

  final SigningKey _key;
  final SignedJwt _token;

  static SigningKey keyOf({required _Pem pem}) {
    final normalised = const PemNormaliser().normalise(
      raw: switch (pem) {
        _Pem.rsaPkcs8 => rsaPkcs8Pem,
        _Pem.ecSec1 => ecSec1Pem,
        _Pem.ecPkcs8 => ecPkcs8Pem,
      },
    );
    final document = switch (normalised) {
      PemAccepted(:final document) => document,
      PemRejected(:final reason) => throw StateError(reason),
    };
    return switch (const Pkcs8KeyReader().read(pem: document)) {
      SigningKeyParsed(:final key) => key,
      SigningKeyRejected(:final reason) => throw StateError(reason),
    };
  }

  static BigInt ecScalarOf({required _Pem pem}) => switch (keyOf(pem: pem)) {
    EcP256SigningKey(:final d) => d,
    RsaSigningKey() => throw StateError('not an EC key'),
  };

  List<_Segment> get _segments => [
    for (final part in _token.value.split('.')) _Segment(part),
  ];

  Map<String, Object?> get header => _segments[0].json;

  Map<String, Object?> get claims => _segments[1].json;

  Uint8List get signature => _segments[2].bytes;

  _Verification get verification {
    final input = Uint8List.fromList(
      utf8.encode('${_segments[0].value}.${_segments[1].value}'),
    );
    return switch (_key) {
      RsaSigningKey(:final modulus) => _verifyRsa(
        modulus: modulus,
        input: input,
      ),
      EcP256SigningKey(:final d) => _verifyEc(d: d, input: input),
    };
  }

  _Verification _verifyRsa({
    required BigInt modulus,
    required Uint8List input,
  }) {
    final verifier = RSASigner(SHA256Digest(), '0609608648016503040201')
      ..init(
        false,
        PublicKeyParameter<RSAPublicKey>(
          RSAPublicKey(modulus, BigInt.from(65537)),
        ),
      );
    return verifier.verifySignature(input, RSASignature(signature))
        ? _Verification.valid
        : _Verification.invalid;
  }

  _Verification _verifyEc({required BigInt d, required Uint8List input}) {
    final curve = ECCurve_secp256r1();
    final verifier = ECDSASigner(SHA256Digest())
      ..init(
        false,
        PublicKeyParameter<ECPublicKey>(ECPublicKey(curve.G * d, curve)),
      );
    return verifier.verifySignature(
          input,
          ECSignature(
            _unsigned(bytes: signature.sublist(0, 32)),
            _unsigned(bytes: signature.sublist(32)),
          ),
        )
        ? _Verification.valid
        : _Verification.invalid;
  }

  static BigInt _unsigned({required List<int> bytes}) => bytes.fold(
    BigInt.zero,
    (final acc, final b) => (acc << 8) | BigInt.from(b),
  );
}
