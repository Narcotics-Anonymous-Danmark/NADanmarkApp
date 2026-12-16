@Tags(['unit'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_l10n/na_l10n.dart';

void main() {
  group('formatting dates', () {
    test('Danish short months read day, month and year', () {
      final danish = LocalDateFormat(language: Language.danish);

      final formatted = danish.format(
        date: _may3,
        pattern: DatePattern.dayShortMonthYear,
      );

      expect(formatted, const FormattedDate('03 maj 2020'));
    });

    test('Danish full months put a dot after the day', () {
      final danish = LocalDateFormat(language: Language.danish);

      final formatted = danish.format(
        date: _may3,
        pattern: DatePattern.dayMonthYear,
      );

      expect(formatted, const FormattedDate('03. maj 2020'));
    });

    test('English short months use English month names', () {
      final english = LocalDateFormat(language: Language.english);

      final formatted = english.format(
        date: const LocalDate(year: 2026, month: 9, day: 10),
        pattern: DatePattern.dayShortMonthYear,
      );

      expect(formatted, const FormattedDate('10 Sep 2026'));
    });
  });

  group('month names', () {
    test('Danish month names start with januar', () {
      final danish = LocalDateFormat(language: Language.danish);

      expect(danish.monthNames.first, const FormattedDate('januar'));
    });

    test('English month names end with December', () {
      final english = LocalDateFormat(language: Language.english);

      expect(english.monthNames.last, const FormattedDate('December'));
    });
  });
}

const LocalDate _may3 = LocalDate(year: 2020, month: 5, day: 3);
