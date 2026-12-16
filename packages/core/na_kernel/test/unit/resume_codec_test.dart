@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/media.dart';

void main() {
  group('resume points', () {
    test('a point encodes to the legacy JSON', () {
      const fixture = _Fixture();

      final text = fixture.encode(point: _point);

      expect(
        text,
        const _Json(
          '{"trackId":"https://example.dk/4.mp3","trackIndex":4,'
          '"position":120,"duration":600,'
          '"updatedAt":"2026-05-01T10:00:00.000Z"}',
        ),
      );
    });

    test('a point survives an encode and decode round trip', () {
      const fixture = _Fixture();

      final text = fixture.encode(point: _point);

      expect(
        fixture.decode(json: text),
        Ok<ResumePoint, DecodeFailure>(value: _point),
      );
    });

    test('an unknown length is not written', () {
      const fixture = _Fixture();

      final text = fixture.encode(
        point: aPoint(
          length: const UnknownLength(),
          updatedAt: Instant(DateTime.utc(2026)),
        ),
      );

      expect(text.value, isNot(contains('duration')));
    });

    test('numbers sent as text or fractions still read', () {
      const fixture = _Fixture();

      final decoded = fixture.decode(
        json: const _Json('{"trackIndex":"4","position":120.7,"trackId":"u"}'),
      );

      expect(
        decoded,
        Ok<ResumePoint, DecodeFailure>(
          value: aPoint(
            trackId: const TrackId('u'),
            length: const UnknownLength(),
            updatedAt: _importTime,
          ),
        ),
      );
    });

    test('rejects a non-numeric track index', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(json: const _Json('{"trackIndex":"x","position":12}')),
        isA<Err<ResumePoint, DecodeFailure>>(),
      );
    });

    test('rejects a missing track index', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(json: const _Json('{"position":12}')),
        isA<Err<ResumePoint, DecodeFailure>>(),
      );
    });

    test('rejects a negative track index', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(json: const _Json('{"trackIndex":-1,"position":12}')),
        isA<Err<ResumePoint, DecodeFailure>>(),
      );
    });

    test('rejects a list instead of an object', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(json: const _Json('[1,2]')),
        isA<Err<ResumePoint, DecodeFailure>>(),
      );
    });

    test('rejects text that is not json', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(json: const _Json('not json')),
        isA<Err<ResumePoint, DecodeFailure>>(),
      );
    });

    test('rejects a boolean position', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(json: const _Json('{"trackIndex":1,"position":true}')),
        isA<Err<ResumePoint, DecodeFailure>>(),
      );
    });
  });

  group('resume index', () {
    test('an index survives a round trip', () {
      const fixture = _Fixture();

      final text = fixture.encodeIndex(index: _index);

      expect(fixture.decodeIndex(json: text), _index);
    });

    test('bad entries are dropped', () {
      const fixture = _Fixture();
      final point = fixture.encode(point: aPoint());

      final decoded = fixture.decodeIndex(
        json: _Json(
          '{"basic-text":${point.value},'
          '"how-and-why":{"trackIndex":"x"},"x":3}',
        ),
      );

      expect(decoded, _index);
    });

    test('a list is an empty index', () {
      const fixture = _Fixture();

      expect(fixture.decodeIndex(json: const _Json('[]')), ResumeIndex.empty);
    });
  });

  group('LenientWholeNumber', () {
    test('keeps whole numbers', () {
      expect(_lenient.fromJson(7), 7);
    });

    test('floors fractions', () {
      expect(_lenient.fromJson(7.9), 7);
    });

    test('floors numeric text', () {
      expect(_lenient.fromJson(' 8.2 '), 8);
    });

    test('drops NaN', () {
      expect(_lenient.fromJson(double.nan), isNull);
      expect(_lenient.fromJson('NaN'), isNull);
    });

    test('drops other text', () {
      expect(_lenient.fromJson('x'), isNull);
    });

    test('keeps absence', () {
      expect(_lenient.fromJson(null), isNull);
    });

    test('writes whole numbers', () {
      expect(_lenient.toJson(3), 3);
    });
  });
}

extension type const _Json(String value) {}

const LenientWholeNumber _lenient = LenientWholeNumber();

final Instant _importTime = Instant(DateTime.utc(2026, 11, 4, 9));

final ResumePoint _point = aPoint(
  updatedAt: Instant(DateTime.utc(2026, 5, 1, 10)),
);

final ResumeIndex _index = ResumeIndex.empty.withPoint(
  id: const PlaylistId('basic-text'),
  point: aPoint(),
);

final class _Fixture {
  const _Fixture();

  static const ResumeCodec _codec = ResumeCodec();

  _Json encode({required ResumePoint point}) =>
      _Json(_codec.encodePoint(point: point));

  Outcome<ResumePoint, DecodeFailure> decode({required _Json json}) =>
      _codec.decodePoint(text: json.value, fallbackTime: _importTime);

  _Json encodeIndex({required ResumeIndex index}) =>
      _Json(_codec.encodeIndex(index: index));

  ResumeIndex decodeIndex({required _Json json}) =>
      _codec.decodeIndex(text: json.value, fallbackTime: _importTime);
}
