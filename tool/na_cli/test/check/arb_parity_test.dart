@Tags(['unit'])
library;

import 'package:na_cli/src/check/arb_parity.dart';
import 'package:test/test.dart';

void main() {
  group('parity', () {
    test('ignores metadata keys', () {
      const fixture = _Fixture(
        english: {'@@locale': 'en', 'hello': 'Hello {name}', '@hello': 'x'},
        danish: {'@@locale': 'da', 'hello': 'Hej {name}'},
      );

      final report = fixture.compare();

      expect(report.verdict, ArbParityVerdict.inParity);
    });
  });

  group('divergence', () {
    test('is the verdict when the files differ', () {
      final report = _Fixture.diverged().compare();

      expect(report.verdict, ArbParityVerdict.diverged);
    });

    test('reports keys missing in Danish', () {
      final report = _Fixture.diverged().compare();

      expect(report.missingInDanish, ['c']);
    });

    test('reports keys missing in English', () {
      final report = _Fixture.diverged().compare();

      expect(report.missingInEnglish, ['d']);
    });

    test('reports placeholder mismatches', () {
      final report = _Fixture.diverged().compare();

      expect(report.placeholderMismatches, ['b']);
    });

    test('lists one problem per finding', () {
      final report = _Fixture.diverged().compare();

      expect(report.problems, hasLength(3));
    });
  });

  group('parse', () {
    test('rejects invalid json', () {
      expect(ArbDocument.parse(text: '['), isA<ArbRejected>());
    });
  });
}

final class _Fixture {
  const _Fixture({
    required Map<String, String> english,
    required Map<String, String> danish,
  }) : _english = english,
       _danish = danish;

  factory _Fixture.diverged() => const _Fixture(
    english: {'a': 'A', 'b': 'B {count}', 'c': 'C'},
    danish: {'a': 'A', 'b': 'B', 'd': 'D'},
  );

  final Map<String, String> _english;
  final Map<String, String> _danish;

  ArbParityReport compare() => const ArbParity().compare(
    english: _document(entries: _english),
    danish: _document(entries: _danish),
  );

  static ArbDocument _document({required Map<String, String> entries}) {
    final pairs = entries.entries.map(
      (final entry) => '"${entry.key}": "${entry.value}"',
    );
    return switch (ArbDocument.parse(text: '{${pairs.join(',')}}')) {
      ArbParsed(:final document) => document,
      ArbRejected() => throw StateError('invalid test ARB'),
    };
  }
}
