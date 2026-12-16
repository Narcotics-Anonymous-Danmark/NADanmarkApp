@Tags(['unit'])
library;

import 'dart:convert';

import 'package:na_cli/src/crypto/pem_normaliser.dart';
import 'package:test/test.dart';

void main() {
  group('a plain PEM', () {
    test('keeps the BEGIN line', () {
      expect(_plain.lines.first, '-----BEGIN EC PRIVATE KEY-----');
    });

    test('keeps the END line', () {
      expect(_plain.lines.last, '-----END EC PRIVATE KEY-----');
    });

    test('renders 64 column lines', () {
      final lines = _plain.lines;

      expect(
        lines.sublist(1, lines.length - 1).map((final l) => l.length),
        everyElement(lessThanOrEqualTo(64)),
      );
    });

    test('is an EC private key', () {
      expect(_plain.accepted.kind, PemKind.ecPrivateKey);
    });
  });

  group('other encodings', () {
    test('accepts newline-escaped PEM', () {
      final escaped = _RawPem(_plain.value.replaceAll('\n', r'\n'));

      expect(escaped.accepted.base64Body, _body);
    });

    test('accepts CRLF PEM', () {
      final crlf = _RawPem(_plain.value.replaceAll('\n', '\r\n'));

      expect(crlf.accepted.base64Body, _body);
    });

    test('accepts base64-wrapped PEM', () {
      final wrapped = _RawPem(base64Encode(utf8.encode(_plain.value)));

      expect(wrapped.accepted.base64Body, _body);
    });
  });

  group('key types', () {
    test('accepts PKCS#8 PRIVATE KEY', () {
      final pkcs8 = _RawPem(
        _plain.value.replaceAll('EC PRIVATE KEY', 'PRIVATE KEY'),
      );

      expect(pkcs8.accepted.kind, PemKind.privateKey);
    });

    test('rejects other types', () {
      expect(
        const PemNormaliser().normalise(
          raw: _plain.value.replaceAll('EC PRIVATE KEY', 'CERTIFICATE'),
        ),
        isA<PemRejected>(),
      );
    });

    test('rejects garbage', () {
      expect(
        const PemNormaliser().normalise(raw: 'hello'),
        isA<PemRejected>(),
      );
    });
  });
}

final String _body = base64Encode(List.generate(100, (final i) => i));

final _RawPem _plain = _RawPem(
  '-----BEGIN EC PRIVATE KEY-----\n$_body\n-----END EC PRIVATE KEY-----\n',
);

extension type const _RawPem(String value) {
  PemDocument get accepted =>
      switch (const PemNormaliser().normalise(raw: value)) {
        PemAccepted(:final document) => document,
        PemRejected(:final reason) => throw StateError(reason),
      };

  List<String> get lines => accepted.render().trim().split('\n');
}
