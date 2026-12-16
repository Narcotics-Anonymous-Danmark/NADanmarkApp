@Tags(['unit'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:na_l10n/na_l10n.dart';

void main() {
  group('below an hour', () {
    test('times read m:ss', () {
      expect(_format.format(duration: Duration.zero).text, '0:00');
      expect(
        _format.format(duration: const Duration(seconds: 65)).text,
        '1:05',
      );
      expect(
        _format.format(duration: const Duration(seconds: 535)).text,
        '8:55',
      );
      expect(
        _format.format(duration: const Duration(minutes: 59, seconds: 59)).text,
        '59:59',
      );
    });
  });

  group('from an hour', () {
    test('times read h:mm:ss', () {
      expect(
        _format.format(duration: const Duration(seconds: 3723)).text,
        '1:02:03',
      );
      expect(
        _format.format(duration: const Duration(seconds: 50038)).text,
        '13:53:58',
      );
    });
  });

  group('edge cases', () {
    test('fractions are floored', () {
      expect(
        _format.format(duration: const Duration(milliseconds: 1999)).text,
        '0:01',
      );
    });

    test('negative times read zero', () {
      expect(
        _format.format(duration: const Duration(seconds: -4)).text,
        '0:00',
      );
    });
  });
}

const PlaybackTimeFormat _format = PlaybackTimeFormat();
