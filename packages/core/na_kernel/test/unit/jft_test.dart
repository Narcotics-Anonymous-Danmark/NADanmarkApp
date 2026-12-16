@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('JftCalendar', () {
    test('a full year has 366 entries', () {
      final fixture = _Fixture.wholeYear();

      expect(
        fixture.calendar.entries,
        hasLength(JftCalendar.expectedEntryCount),
      );
    });

    test('a full year has no missing days', () {
      final fixture = _Fixture.wholeYear();

      expect(fixture.calendar.missingDays, isEmpty);
    });

    test('selects the entry for the calendar day', () {
      final fixture = _Fixture.wholeYear();

      final lookup = fixture.calendar.entryFor(
        date: const LocalDate(year: 2026, month: 5, day: 3),
      );

      expect(
        lookup,
        JftFound(
          entry: _entry(day: const DayOfMonth(3), month: DanishMonth.maj),
        ),
      );
    });

    test('selects the leap day entry', () {
      final fixture = _Fixture.wholeYear();

      final lookup = fixture.calendar.entryFor(
        date: const LocalDate(year: 2028, month: 2, day: 29),
      );

      expect(
        lookup,
        JftFound(
          entry: _entry(day: const DayOfMonth(29), month: DanishMonth.februar),
        ),
      );
    });

    test('reports missing days', () {
      final fixture = _Fixture.withoutFirstDaysAndASecondJanuary2();

      expect(fixture.calendar.missingDays, contains('1. januar'));
      expect(fixture.calendar.missingDays, contains('1. december'));
    });

    test('reports duplicated days', () {
      final fixture = _Fixture.withoutFirstDaysAndASecondJanuary2();

      expect(fixture.calendar.missingDays, contains('2. januar'));
    });

    test('a missing day is looked up as missing', () {
      final fixture = _Fixture.withoutFirstDaysAndASecondJanuary2();

      final lookup = fixture.calendar.entryFor(
        date: const LocalDate(year: 2026, month: 1, day: 1),
      );

      expect(
        lookup,
        const JftMissing(date: LocalDate(year: 2026, month: 1, day: 1)),
      );
    });
  });

  group('JftClosing', () {
    test('splits the Danish lead from the body', () {
      expect(
        JftClosing.parse(text: 'Bare for i dag: Jeg vil.'),
        const JftClosingWithLead(body: JftClosingBody('Jeg vil.')),
      );
    });

    test('a closing with the lead keeps its full text', () {
      expect(
        JftClosing.parse(text: 'Bare for i dag: Jeg vil.').fullText,
        'Bare for i dag: Jeg vil.',
      );
    });

    test('keeps text without the lead as plain', () {
      expect(
        JftClosing.parse(text: 'Noget andet'),
        const JftClosingPlain(body: JftClosingBody('Noget andet')),
      );
    });

    test('a plain closing keeps its full text', () {
      expect(JftClosing.parse(text: 'Noget andet').fullText, 'Noget andet');
    });
  });

  group('DanishMonth', () {
    test('parses Danish names', () {
      expect(
        DanishMonth.parse(name: 'maj'),
        const Ok<DanishMonth, DecodeFailure>(value: DanishMonth.maj),
      );
    });

    test('rejects other names', () {
      expect(
        DanishMonth.parse(name: 'may'),
        isA<Err<DanishMonth, DecodeFailure>>(),
      );
    });

    test('maps numbers', () {
      expect(DanishMonth.ofNumber(number: 12), DanishMonth.december);
    });

    test('labels entry dates', () {
      expect(
        _entry(day: const DayOfMonth(1), month: DanishMonth.januar).dateLabel,
        '1. januar',
      );
    });
  });
}

JftEntry _entry({required DayOfMonth day, required DanishMonth month}) =>
    JftEntry(
      day: day,
      month: month,
      title: JftTitle('Title ${day.value}/${month.number}'),
      quote: const JftQuote('Quote'),
      source: const JftSource('Source'),
      text: const JftText('Text'),
      closing: JftClosing.parse(text: 'Bare for i dag: body'),
    );

final class _Fixture {
  factory _Fixture.wholeYear() =>
      _Fixture._(calendar: JftCalendar(entries: _wholeYear()));

  factory _Fixture.withoutFirstDaysAndASecondJanuary2() => _Fixture._(
    calendar: JftCalendar(
      entries: List.unmodifiable([
        ..._wholeYear().where((entry) => entry.day.value != 1),
        _entry(day: const DayOfMonth(2), month: DanishMonth.januar),
      ]),
    ),
  );

  const _Fixture._({required this.calendar});

  final JftCalendar calendar;

  static List<JftEntry> _wholeYear() => List.unmodifiable(
    DanishMonth.values.expand(
      (month) => List.generate(
        month.daysInLeapYear,
        (index) => _entry(day: DayOfMonth(index + 1), month: month),
      ),
    ),
  );
}
