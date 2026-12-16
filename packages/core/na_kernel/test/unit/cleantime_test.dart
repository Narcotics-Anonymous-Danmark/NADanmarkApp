@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/dates.dart';

void main() {
  group('restoring profiles', () {
    test('restoring nothing creates the fallback profile', () {
      final fixture = _Fixture(names: const [], active: const ProfileIndex(3));

      expect(fixture.entries, [_fallback]);
    });

    test('restoring nothing selects the fallback profile', () {
      final fixture = _Fixture(names: const [], active: const ProfileIndex(3));

      expect(fixture.active, const ProfileIndex(0));
    });

    test('restoring clamps an active index past the end', () {
      final fixture = _Fixture(
        names: const [_anna, _bo],
        active: const ProfileIndex(7),
      );

      expect(fixture.active, const ProfileIndex(1));
    });

    test('restoring clamps a negative active index', () {
      final fixture = _Fixture(
        names: const [_anna, _bo],
        active: const ProfileIndex(-2),
      );

      expect(fixture.active, const ProfileIndex(0));
    });
  });

  group('editing profiles', () {
    test('adding appends the new profile', () {
      final fixture = _Fixture(names: const [_anna]);

      final edited = fixture.add(profile: _profile(name: _bo));

      expect(edited.names, [_anna, _bo]);
    });

    test('adding selects the new profile', () {
      final fixture = _Fixture(names: const [_anna]);

      final edited = fixture.add(profile: _profile(name: _bo));

      expect(edited.activeProfile.name, _bo);
    });

    test('renaming renames the active profile', () {
      final fixture = _Fixture(
        names: const [_anna, _bo],
        active: const ProfileIndex(1),
      );

      final edited = fixture.rename(name: _carl);

      expect(edited.names, [_anna, _carl]);
    });

    test('renaming keeps the clean date', () {
      final fixture = _Fixture(
        names: const [_anna, _bo],
        active: const ProfileIndex(1),
      );

      final edited = fixture.rename(name: _carl);

      expect(edited.activeProfile.cleanDate, _profile().cleanDate);
    });

    test('changing the date changes the active profile', () {
      final fixture = _Fixture(names: const [_anna, _bo]);

      final edited = fixture.changeDate(
        cleanDate: aDate(year: 2020, month: 1, day: 15),
      );

      expect(
        edited.entries.first.cleanDate,
        aDate(year: 2020, month: 1, day: 15),
      );
    });

    test('changing the date leaves the other profiles alone', () {
      final fixture = _Fixture(names: const [_anna, _bo]);

      final edited = fixture.changeDate(
        cleanDate: aDate(year: 2020, month: 1, day: 15),
      );

      expect(edited.entries.last.cleanDate, _profile().cleanDate);
    });

    test('selecting clamps to the list', () {
      final fixture = _Fixture(names: const [_anna, _bo]);

      final edited = fixture.select(index: const ProfileIndex(9));

      expect(edited.active, const ProfileIndex(1));
    });

    test('deleting removes the active profile', () {
      final fixture = _Fixture(
        names: const [_anna, _bo, _carl],
        active: const ProfileIndex(2),
      );

      final edited = fixture.deleteActive();

      expect(edited.names, [_anna, _bo]);
    });

    test('deleting selects the first profile', () {
      final fixture = _Fixture(
        names: const [_anna, _bo, _carl],
        active: const ProfileIndex(2),
      );

      final edited = fixture.deleteActive();

      expect(edited.active, const ProfileIndex(0));
    });

    test('deleting the last profile recreates the fallback', () {
      final fixture = _Fixture(names: const [_anna]);

      final edited = fixture.deleteActive();

      expect(edited.entries, [_fallback]);
    });
  });

  group('profile values', () {
    test('names are trimmed on request', () {
      expect(const ProfileName('  Bo ').trimmed, _bo);
    });

    test('profiles compare by value', () {
      expect(
        _Fixture(names: const [_anna]).profiles,
        _Fixture(names: const [_anna]).profiles,
      );
    });

    test('equal profiles hash alike', () {
      expect(
        _Fixture(names: const [_anna]).profiles.hashCode,
        _Fixture(names: const [_anna]).profiles.hashCode,
      );
    });

    test('profiles with other names differ', () {
      expect(
        _Fixture(names: const [_anna]).profiles,
        isNot(_Fixture(names: const [_bo]).profiles),
      );
    });

    test('a profile describes its name', () {
      expect(_profile().toString(), contains(_anna));
    });

    test('a profile list describes its names', () {
      expect(
        _Fixture(names: const [_anna]).profiles.toString(),
        contains(_anna),
      );
    });
  });

  group('CleanTime', () {
    test('breakdown for a known date', () {
      expect(
        CleanTime.between(
          cleanDate: aDate(year: 2023, month: 1, day: 31),
          today: aDate(year: 2026, month: 3, day: 1),
        ),
        _cleanTime(
          years: const YearCount(3),
          months: const MonthCount(1),
          days: const DayCount(1),
          allMonths: const MonthCount(37),
          monthDays: const DayCount(1),
          totalDays: const DayCount(1125),
        ),
      );
    });

    test('month-end clean date', () {
      expect(
        CleanTime.between(
          cleanDate: aDate(year: 2023, month: 8, day: 31),
          today: aDate(year: 2024, month: 2, day: 29),
        ).yearsMonthsDays,
        const YearsMonthsDays(
          years: YearCount(0),
          months: MonthCount(6),
          days: DayCount(0),
        ),
      );
    });

    test('a clean date after today counts as today', () {
      expect(
        CleanTime.between(cleanDate: aDate(day: 12), today: aDate()),
        _cleanTime(
          years: const YearCount(0),
          months: const MonthCount(0),
          days: const DayCount(0),
          allMonths: const MonthCount(0),
          monthDays: const DayCount(0),
          totalDays: const DayCount(0),
        ),
      );
    });

    test('values describe themselves', () {
      expect(_annaCleanTime().toString(), contains('6, 4, 7'));
    });

    test('equal values hash alike', () {
      expect(_annaCleanTime().hashCode, _annaCleanTime().hashCode);
    });

    test('months and days describe themselves', () {
      expect(_annaCleanTime().monthsDays.toString(), contains('76'));
    });
  });

  group('AnniversaryToday', () {
    test('one year shows the year tag', () {
      expect(
        AnniversaryToday.of(cleanDate: aDate(year: 2025), today: aDate()),
        const OnAnniversary(
          anniversary: Anniversary(
            kind: AnniversaryKind.oneYear,
            offset: AfterYears(years: YearCount(1)),
          ),
        ),
      );
    });

    test('multi-year anniversary', () {
      expect(
        AnniversaryToday.of(cleanDate: aDate(year: 2021), today: aDate()),
        OnAnniversary(
          anniversary: Anniversary.afterYears(years: const YearCount(5)),
        ),
      );
    });

    test('multi-year anniversaries show the years key tag', () {
      expect(AnniversaryKind.years.keyTag, const KeyTagName('x-years'));
    });

    test('day anniversaries', () {
      expect(
        AnniversaryToday.of(cleanDate: aDate(day: 9), today: aDate()),
        const OnAnniversary(
          anniversary: Anniversary(
            kind: AnniversaryKind.oneDay,
            offset: AfterDays(days: DayCount(1)),
          ),
        ),
      );
    });

    test('no anniversary between milestones', () {
      expect(
        AnniversaryToday.of(
          cleanDate: aDate().plusDays(days: -45),
          today: aDate(),
        ),
        const NoAnniversary(),
      );
    });

    test('no anniversary for a clean date after today', () {
      expect(
        AnniversaryToday.of(cleanDate: aDate(day: 12), today: aDate()),
        const NoAnniversary(),
      );
    });
  });

  group('UpcomingAnniversary', () {
    test('window for a recent clean date', () {
      expect(_upcomingFor(cleanDate: aDate().plusDays(days: -10)), [
        '30 days',
        '60 days',
        '90 days',
        '6 months',
        '9 months',
        '1 years',
        '18 months',
        '2 years',
      ]);
    });

    test('window for an old clean date', () {
      expect(
        _upcomingFor(
          cleanDate: aDate().plusYears(years: -4).plusDays(days: -200),
        ),
        ['5 years', '6 years'],
      );
    });

    test('a clean date after the window has no anniversaries', () {
      expect(_upcomingFor(cleanDate: aDate(year: 2030)), isEmpty);
    });

    test('values compare by value', () {
      expect(_firstUpcoming(), _firstUpcoming());
    });

    test('values hash', () {
      expect(_firstUpcoming().hashCode, isA<int>());
    });

    test('values describe their kind', () {
      expect(_firstUpcoming().toString(), contains('thirtyDays'));
    });

    test('no anniversary describes itself', () {
      expect(const NoAnniversary().toString(), 'NoAnniversary()');
    });

    test('no anniversaries hash alike', () {
      expect(const NoAnniversary().hashCode, const NoAnniversary().hashCode);
    });

    test('offsets in different units differ', () {
      expect(
        const AfterDays(days: DayCount(1)),
        isNot(const AfterMonths(months: MonthCount(1))),
      );
    });
  });
}

const ProfileName _anna = ProfileName('Anna');
const ProfileName _bo = ProfileName('Bo');
const ProfileName _carl = ProfileName('Carl');

final CleantimeProfile _fallback = _profile(
  name: const ProfileName('Profile 1'),
  cleanDate: aDate(),
);

CleantimeProfile _profile({
  ProfileName name = _anna,
  LocalDate cleanDate = const LocalDate(year: 2020, month: 5, day: 3),
}) => CleantimeProfile(name: name, cleanDate: cleanDate);

CleanTime _cleanTime({
  required YearCount years,
  required MonthCount months,
  required DayCount days,
  required MonthCount allMonths,
  required DayCount monthDays,
  required DayCount totalDays,
}) => CleanTime(
  yearsMonthsDays: YearsMonthsDays(years: years, months: months, days: days),
  monthsDays: MonthsDays(months: allMonths, days: monthDays),
  days: totalDays,
);

CleanTime _annaCleanTime() => CleanTime.between(
  cleanDate: aDate(year: 2020, month: 5, day: 3),
  today: aDate(),
);

UpcomingAnniversary _firstUpcoming() =>
    UpcomingAnniversary.within(cleanDate: aDate(day: 1), today: aDate()).first;

List<String> _upcomingFor({required LocalDate cleanDate}) => List.unmodifiable(
  UpcomingAnniversary.within(
    cleanDate: cleanDate,
    today: aDate(),
  ).map((upcoming) => upcoming.anniversary.offset.toString()),
);

final class _Fixture {
  factory _Fixture({
    required List<ProfileName> names,
    ProfileIndex active = const ProfileIndex(0),
  }) => _Fixture._(
    profiles: CleantimeProfiles.restore(
      entries: List.unmodifiable(names.map((name) => _profile(name: name))),
      active: active,
      fallback: _fallback,
    ),
  );

  const _Fixture._({required this.profiles});

  final CleantimeProfiles profiles;

  List<CleantimeProfile> get entries => profiles.entries;

  List<ProfileName> get names =>
      List.unmodifiable(entries.map((profile) => profile.name));

  ProfileIndex get active => profiles.active;

  CleantimeProfile get activeProfile => profiles.activeProfile;

  _Fixture add({required CleantimeProfile profile}) =>
      _Fixture._(profiles: profiles.add(profile: profile));

  _Fixture rename({required ProfileName name}) =>
      _Fixture._(profiles: profiles.rename(name: name));

  _Fixture changeDate({required LocalDate cleanDate}) =>
      _Fixture._(profiles: profiles.changeDate(cleanDate: cleanDate));

  _Fixture select({required ProfileIndex index}) =>
      _Fixture._(profiles: profiles.select(index: index));

  _Fixture deleteActive() =>
      _Fixture._(profiles: profiles.deleteActive(fallback: _fallback));
}
