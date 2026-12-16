@Tags(['unit'])
library;

import 'dart:convert';

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('CalendarMapper', () {
    test('a full row maps to a calendar event', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(thumbnail: const _Raw('"https://img.test/k.jpg"'))],
      );

      expect(events, [
        CalendarEvent(
          name: const EventName('Konvent'),
          town: const EventTown('Aarhus'),
          date: const LocalDate(year: 2026, month: 10, day: 3),
          start: const StartsAt(
            time: LocalTime(hour: HourOfDay(19), minute: MinuteOfHour(30)),
          ),
          thumbnail: ThumbnailAt(
            url: ThumbnailUrl(Uri.parse('https://img.test/k.jpg')),
          ),
          page: EventPageUrl(Uri.parse('https://nadanmark.dk/event/x')),
        ),
      ]);
    });

    test('an empty start time reads as no start time', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(time: const _Raw('""'))],
      );

      expect(events.single.start, const NoStartTime());
    });

    test('a null start time reads as no start time', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(time: const _Raw('null'))],
      );

      expect(events.single.start, const NoStartTime());
    });

    test('a non-time start text reads as no start time', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(time: const _Raw('"later"'))],
      );

      expect(events.single.start, const NoStartTime());
    });

    test('an out-of-range start time reads as no start time', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(time: const _Raw('"25:00:00"'))],
      );

      expect(events.single.start, const NoStartTime());
    });

    test('a valid start time reads as a start', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(time: const _Raw('"09:05"'))],
      );

      expect(
        events.single.start,
        const StartsAt(
          time: LocalTime(hour: HourOfDay(9), minute: MinuteOfHour(5)),
        ),
      );
    });

    test('an empty thumbnail reads as none', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(thumbnail: const _Raw('""'))],
      );

      expect(events.single.thumbnail, const NoThumbnail());
    });

    test('a null thumbnail reads as none', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(thumbnail: const _Raw('null'))],
      );

      expect(events.single.thumbnail, const NoThumbnail());
    });

    test('a thumbnail without a scheme reads as none', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(thumbnail: const _Raw('"img.jpg"'))],
      );

      expect(events.single.thumbnail, const NoThumbnail());
    });

    test('a thumbnail with a non-web scheme reads as none', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [fixture.row(thumbnail: const _Raw('"ftp://x.test/a"'))],
      );

      expect(events.single.thumbnail, const NoThumbnail());
    });

    test('rows without a valid date or page URL are skipped', () {
      const fixture = _Fixture();

      final events = fixture.eventsOfRows(
        rows: [
          fixture.row(url: const _Raw('"https://nadanmark.dk/event/a"')),
          fixture.row(date: const _Raw('"soon"')),
          fixture.row(date: const _Raw('"2026-02-30"')),
          fixture.row(url: const _Raw('""')),
          fixture.row(url: const _Raw('"/event/relative"')),
          const _Body('"not an object"'),
          fixture.row(url: const _Raw('"https://nadanmark.dk/event/b"')),
        ],
      );

      expect(events.map((event) => event.page.uri.path), [
        '/event/a',
        '/event/b',
      ]);
    });

    test('numbers in text fields are read leniently', () {
      const fixture = _Fixture();

      final events = fixture.eventsOf(body: _numericName);

      expect(events.single.name, const EventName('2027'));
    });

    test('a missing town reads as empty', () {
      const fixture = _Fixture();

      final events = fixture.eventsOf(body: _numericName);

      expect(events.single.town, const EventTown(''));
    });

    test('an empty object is an empty feed', () {
      const fixture = _Fixture();

      expect(fixture.eventsOf(body: const _Body('{}')), isEmpty);
    });

    test('an object with other keys fails', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(body: const _Body('{"code": "x"}')),
        isA<Err<List<CalendarEvent>, DecodeFailure>>(),
      );
    });

    test('a text body fails', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(body: const _Body('"text"')),
        isA<Err<List<CalendarEvent>, DecodeFailure>>(),
      );
    });

    test('the DTO writes snake case keys', () {
      expect(
        const CalendarEventDto(
          eventName: 'A',
          eventStartDate: '2026-01-01',
        ).toJson(),
        {'event_name': 'A', 'event_start_date': '2026-01-01'},
      );
    });
  });

  group('LocalTime.parseClock', () {
    test('reads hours, minutes and seconds', () {
      expect(
        LocalTime.parseClock(text: '19:30:00'),
        const Ok<LocalTime, DecodeFailure>(
          value: LocalTime(hour: HourOfDay(19), minute: MinuteOfHour(30)),
        ),
      );
    });

    test('reads hours without minutes', () {
      expect(
        LocalTime.parseClock(text: '7'),
        const Ok<LocalTime, DecodeFailure>(
          value: LocalTime(hour: HourOfDay(7), minute: MinuteOfHour(0)),
        ),
      );
    });

    test('rejects malformed clocks', () {
      for (final text in _invalidClocks) {
        expect(
          LocalTime.parseClock(text: text.json),
          isA<Err<LocalTime, DecodeFailure>>(),
        );
      }
    });
  });
}

extension type const _Body(String json) {}

extension type const _Raw(String json) {}

const List<_Raw> _invalidClocks = [
  _Raw(''),
  _Raw('x'),
  _Raw('24:00'),
  _Raw('12:60'),
  _Raw('-1:00'),
  _Raw('12:xx'),
];

const _Body _numericName = _Body(
  '[{"event_name": 2027, "event_start_date": "2027-01-01", '
  '"url": "https://nadanmark.dk/e"}]',
);

final class _Fixture {
  const _Fixture();

  static const CalendarMapper _mapper = CalendarMapper();

  Outcome<List<CalendarEvent>, DecodeFailure> decode({
    required _Body body,
  }) => _mapper.events(json: jsonDecode(body.json));

  List<CalendarEvent> eventsOf({required _Body body}) =>
      switch (decode(body: body)) {
        Ok(:final value) => value,
        Err(:final error) => throw StateError('$error'),
      };

  List<CalendarEvent> eventsOfRows({required List<_Body> rows}) => eventsOf(
    body: _Body('[${rows.map((row) => row.json).join(',')}]'),
  );

  _Body row({
    _Raw date = const _Raw('"2026-10-03"'),
    _Raw time = const _Raw('"19:30:00"'),
    _Raw thumbnail = const _Raw('""'),
    _Raw url = const _Raw('"https://nadanmark.dk/event/x"'),
  }) => _Body(
    '{"event_name": " Konvent ", "event_start_date": ${date.json}, '
    '"event_start_time": ${time.json}, "location_town": "Aarhus ", '
    '"thumbnail": ${thumbnail.json}, "url": ${url.json}}',
  );
}
