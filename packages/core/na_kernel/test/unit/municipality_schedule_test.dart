@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/meetings.dart';

void main() {
  group('Municipalities', () {
    test('rows are unique in server order and Online is last', () {
      final directory = Municipality.directory(
        names: const [
          MunicipalityName('Aarhus'),
          MunicipalityName('Aarhus'),
          MunicipalityName('København'),
          MunicipalityName(''),
          MunicipalityName('Online møde'),
          MunicipalityName('Viborg.'),
        ],
      );

      expect(directory.map((municipality) => municipality.toString()), [
        'Aarhus',
        'København',
        'Online',
      ]);
    });

    test('blank names normalise to Online', () {
      expect(
        Municipality.normalise(raw: const MunicipalityName('')),
        const OnlineMunicipality(),
      );
      expect(
        Municipality.normalise(raw: const MunicipalityName('  ')),
        const OnlineMunicipality(),
      );
    });

    test('online aliases normalise to Online', () {
      expect(
        Municipality.normalise(raw: const MunicipalityName('Online møde')),
        const OnlineMunicipality(),
      );
      expect(
        Municipality.normalise(raw: const MunicipalityName('Viborg online')),
        const OnlineMunicipality(),
      );
      expect(
        Municipality.normalise(raw: const MunicipalityName('Viborg.')),
        const OnlineMunicipality(),
      );
    });

    test('other names are trimmed and kept', () {
      expect(
        Municipality.normalise(raw: const MunicipalityName(' Viborg ')),
        const NamedMunicipality(name: MunicipalityName('Viborg')),
      );
    });
  });

  group('Weekday grouping and ordering', () {
    test('Monday first moves Sunday to the end', () {
      final fixture = _Fixture.sundayAndMonday();

      final sections = fixture.sections(firstDay: FirstDayOfWeek.monday);

      expect(sections.map((section) => section.weekday), [
        Weekday.monday,
        Weekday.sunday,
      ]);
    });

    test('Sunday first keeps Sunday at the start', () {
      final fixture = _Fixture.sundayAndMonday();

      final sections = fixture.sections(firstDay: FirstDayOfWeek.sunday);

      expect(sections.map((section) => section.weekday), [
        Weekday.sunday,
        Weekday.monday,
      ]);
    });

    test('a day is sorted by start time, ties in server order', () {
      final fixture = _Fixture.sundayAndMonday();

      final monday = fixture.sections(firstDay: FirstDayOfWeek.monday).first;

      expect(monday.meetings.map((meeting) => meeting.id), const [
        MeetingId(3),
        MeetingId(2),
        MeetingId(4),
      ]);
    });

    test('a day counts its meetings', () {
      final fixture = _Fixture.sundayAndMonday();

      final monday = fixture.sections(firstDay: FirstDayOfWeek.monday).first;

      expect(monday.count, 3);
      expect(monday.toString(), 'monday (3)');
    });

    test('days without meetings get no section', () {
      const fixture = _Fixture(meetings: []);

      expect(fixture.sections(firstDay: FirstDayOfWeek.monday), isEmpty);
    });
  });

  group('Day filters', () {
    test('the day filter keeps one day', () {
      final fixture = _Fixture.fridayAndMonday();

      final ids = fixture.filteredIds(
        day: DayFilter.of(weekdays: const {Weekday.friday}),
      );

      expect(ids, const [
        MeetingId(1),
        MeetingId(2),
        MeetingId(3),
        MeetingId(4),
      ]);
    });

    test('several days keep every selected day', () {
      final fixture = _Fixture.fridayAndMonday(
        extra: [aMeeting(id: 6, weekday: Weekday.wednesday, hour: 19)],
      );

      final ids = fixture.filteredIds(
        day: DayFilter.of(weekdays: const {Weekday.monday, Weekday.friday}),
      );

      expect(ids, const [
        MeetingId(1),
        MeetingId(2),
        MeetingId(3),
        MeetingId(4),
        MeetingId(5),
      ]);
    });

    test('no day selected means all days', () {
      expect(DayFilter.of(weekdays: const {}), const AllDays());
    });

    test('every day selected means all days', () {
      expect(DayFilter.of(weekdays: Weekday.values.toSet()), const AllDays());
    });

    test('some days selected are selected days', () {
      expect(
        DayFilter.of(weekdays: const {Weekday.friday}),
        isA<SelectedDays>(),
      );
    });

    test('selected days are listed Monday first', () {
      expect(_threeDays().orderedFrom(firstDay: FirstDayOfWeek.monday), [
        Weekday.monday,
        Weekday.friday,
        Weekday.sunday,
      ]);
    });

    test('selected days are listed Sunday first', () {
      expect(_threeDays().orderedFrom(firstDay: FirstDayOfWeek.sunday), [
        Weekday.sunday,
        Weekday.monday,
        Weekday.friday,
      ]);
    });

    test('all days list no days', () {
      expect(
        const AllDays().orderedFrom(firstDay: FirstDayOfWeek.monday),
        isEmpty,
      );
    });

    test('filters compare by value', () {
      expect(const AllDays(), const AllDays());
      expect(
        DayFilter.of(weekdays: const {Weekday.friday}),
        DayFilter.of(weekdays: const {Weekday.friday}),
      );
    });
  });

  group('Hour filters', () {
    test('an hour range reads from the full hour to minute 59', () {
      expect(_evening.from.hhmm, '18:00');
      expect(_evening.until.hhmm, '20:59');
    });

    test('the whole day reads from midnight to 23:59', () {
      expect(HourRange.wholeDay.from.hhmm, '00:00');
      expect(HourRange.wholeDay.until.hhmm, '23:59');
    });

    test('the hour range filters by start hour inclusively', () {
      final fixture = _Fixture.fridayAndMonday();

      final ids = fixture.filteredIds(hours: _evening);

      expect(ids, const [MeetingId(2), MeetingId(3), MeetingId(5)]);
    });

    test('filtering recomputes the section counts', () {
      final fixture = _Fixture.fridayAndMonday();

      final sections = fixture.filteredSections(hours: _evening);

      expect(sections.map((section) => section.toString()), [
        'monday (1)',
        'friday (2)',
      ]);
    });

    test('ranges compare by value', () {
      expect(
        const HourRange(lower: HourOfDay(1), upper: HourOfDay(2)),
        const HourRange(lower: HourOfDay(1), upper: HourOfDay(2)),
      );
    });

    test('the whole day describes itself', () {
      expect(HourRange.wholeDay.toString(), '0-23');
    });
  });
}

const HourRange _evening = HourRange(
  lower: HourOfDay(18),
  upper: HourOfDay(20),
);

DayFilter _threeDays() => DayFilter.of(
  weekdays: const {Weekday.sunday, Weekday.friday, Weekday.monday},
);

final class _Fixture {
  const _Fixture({required List<Meeting> meetings}) : _meetings = meetings;

  factory _Fixture.sundayAndMonday() => _Fixture(
    meetings: [
      aMeeting(id: 1, weekday: Weekday.sunday, hour: 11),
      aMeeting(id: 2, weekday: Weekday.monday, hour: 19),
      aMeeting(id: 3, weekday: Weekday.monday, hour: 17, minute: 30),
      aMeeting(id: 4, weekday: Weekday.monday, hour: 19),
    ],
  );

  factory _Fixture.fridayAndMonday({List<Meeting> extra = const []}) =>
      _Fixture(
        meetings: [
          aMeeting(id: 1, weekday: Weekday.friday, hour: 17, minute: 30),
          aMeeting(id: 2, weekday: Weekday.friday, hour: 18),
          aMeeting(id: 3, weekday: Weekday.friday, hour: 20, minute: 59),
          aMeeting(id: 4, weekday: Weekday.friday, hour: 21),
          aMeeting(id: 5, weekday: Weekday.monday, hour: 19),
          ...extra,
        ],
      );

  static const MeetingSchedule _schedule = MeetingSchedule();

  final List<Meeting> _meetings;

  List<DaySection> sections({required FirstDayOfWeek firstDay}) =>
      _schedule.group(meetings: _meetings, firstDay: firstDay);

  List<Meeting> filtered({
    DayFilter day = const AllDays(),
    HourRange hours = HourRange.wholeDay,
  }) => _schedule.filter(meetings: _meetings, day: day, hours: hours);

  List<MeetingId> filteredIds({
    DayFilter day = const AllDays(),
    HourRange hours = HourRange.wholeDay,
  }) => List.unmodifiable(
    filtered(day: day, hours: hours).map((meeting) => meeting.id),
  );

  List<DaySection> filteredSections({required HourRange hours}) =>
      _schedule.group(
        meetings: filtered(hours: hours),
        firstDay: FirstDayOfWeek.monday,
      );
}
