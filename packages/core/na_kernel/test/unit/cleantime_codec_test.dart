@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/dates.dart';

void main() {
  group('profiles', () {
    test('encode to the legacy JSON', () {
      const fixture = _Fixture();

      final text = fixture.encode(profiles: _profiles);

      expect(
        text,
        const _Text(
          '[{"name":"Anna","cleanDate":"2020-05-03"},'
          '{"name":"Bo","cleanDate":"2024-02-29"}]',
        ),
      );
    });

    test('survive an encode and decode round trip', () {
      const fixture = _Fixture();

      final text = fixture.encode(profiles: _profiles);

      expect(fixture.decoded(text: text), _profiles);
    });

    test('text that is not a list is a decode failure', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(text: const _Text('"oops"')),
        isA<Err<List<CleantimeProfile>, DecodeFailure>>(),
      );
    });

    test('text that is not JSON is a decode failure', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(text: const _Text('not json')),
        isA<Err<List<CleantimeProfile>, DecodeFailure>>(),
      );
    });

    test('entries with a blank name or a bad date are dropped', () {
      const fixture = _Fixture();

      final profiles = fixture.decoded(
        text: const _Text(
          '[{"name":" Anna ","cleanDate":"2020-05-03"}, '
          '{"name":"  ","cleanDate":"2020-05-03"}, '
          '{"name":"Bo","cleanDate":"2020-02-30"}, '
          '{"name":"Carl"}, 7]',
        ),
      );

      expect(profiles, [
        CleantimeProfile(
          name: const ProfileName('Anna'),
          cleanDate: aDate(year: 2020, month: 5, day: 3),
        ),
      ]);
    });
  });

  group('the active index', () {
    test('encodes as its number', () {
      expect(_codec.encodeActive(index: const ProfileIndex(1)), '1');
    });

    test('decodes from padded text', () {
      expect(
        _codec.decodeActive(text: ' 1 '),
        const Ok<ProfileIndex, DecodeFailure>(value: ProfileIndex(1)),
      );
    });

    test('rejects text that is not a number', () {
      expect(
        _codec.decodeActive(text: 'one'),
        isA<Err<ProfileIndex, DecodeFailure>>(),
      );
    });
  });
}

extension type const _Text(String value) {}

const CleantimeProfilesCodec _codec = CleantimeProfilesCodec();

final List<CleantimeProfile> _profiles = List.unmodifiable([
  CleantimeProfile(
    name: const ProfileName('Anna'),
    cleanDate: aDate(year: 2020, month: 5, day: 3),
  ),
  CleantimeProfile(
    name: const ProfileName('Bo'),
    cleanDate: aDate(year: 2024, month: 2, day: 29),
  ),
]);

final class _Fixture {
  const _Fixture();

  _Text encode({required List<CleantimeProfile> profiles}) =>
      _Text(_codec.encodeProfiles(profiles: profiles));

  Outcome<List<CleantimeProfile>, DecodeFailure> decode({
    required _Text text,
  }) => _codec.decodeProfiles(text: text.value);

  List<CleantimeProfile> decoded({required _Text text}) =>
      switch (decode(text: text)) {
        Ok(:final value) => value,
        Err(:final error) => throw StateError('$error'),
      };
}
