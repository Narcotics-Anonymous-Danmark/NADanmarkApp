@Tags(['unit'])
library;

import 'package:feature_cleantime/feature_cleantime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('opening', () {
    test('starts loading', () {
      final fixture = _Fixture();

      expect(fixture.state, isA<Loading<CleantimeView>>());
    });

    test('first open creates and saves the default profile', () async {
      final fixture = _Fixture();

      await fixture.open();

      expect(fixture.view.profiles.entries, [_defaultProfile]);
      expect(fixture.saved, [_defaultProfile]);
      expect(fixture.replaceCalls, const CallCount(1));
    });

    test('the default name follows the language', () async {
      final fixture = _Fixture(storedValues: const {'language': 'en'});

      await fixture.open();

      expect(fixture.view.active.name, const ProfileName('Profile 1'));
    });

    test('stored profiles are restored without saving', () async {
      final fixture = _Fixture(
        storedValues: aStoredCleantimeProfiles(
          entries: [
            aCleantimeProfile(),
            aCleantimeProfile(name: bo),
          ],
          active: const ProfileIndex(1),
        ),
      );

      await fixture.open();

      expect(fixture.view.active.name, bo);
      expect(fixture.replaceCalls, const CallCount(0));
    });
  });

  group('editing', () {
    test('adding a trimmed profile makes it active', () async {
      final fixture = _Fixture(storedValues: _anna);
      final controller = await fixture.open();

      await controller.add(name: const ProfileName('  Bo '));

      expect(
        fixture.view.active,
        aCleantimeProfile(name: bo, cleanDate: september10),
      );
    });

    test('renaming and changing the date persist', () async {
      final fixture = _Fixture(storedValues: _anna);
      final controller = await fixture.open();
      await controller.add(name: bo);

      await controller.rename(name: const ProfileName('Carl'));
      await controller.changeDate(
        cleanDate: const LocalDate(year: 2020, month: 5, day: 3),
      );

      expect(fixture.saved, [aCleantimeProfile(), _carl]);
    });

    test('selecting persists the active index', () async {
      final fixture = _Fixture(storedValues: _annaAndCarlWithCarlActive);
      final controller = await fixture.open();

      await controller.select(index: const ProfileIndex(0));

      expect(fixture.stored['activeCleantimeProfile'], '0');
    });

    test('deleting the active profile persists', () async {
      final fixture = _Fixture(
        storedValues: aStoredCleantimeProfiles(
          entries: [aCleantimeProfile(), _carl],
        ),
      );
      final controller = await fixture.open();

      await controller.deleteActive();

      expect(fixture.saved, [_carl]);
    });

    test('deleting the last profile recreates the default', () async {
      final fixture = _Fixture(storedValues: _anna);
      final controller = await fixture.open();

      await controller.deleteActive();

      expect(fixture.saved.single.name, const ProfileName('Profil 1'));
    });

    test('edits reschedule the notifications', () async {
      final fixture = _Fixture(storedValues: _anna);
      final controller = await fixture.open();

      await controller.add(name: bo);
      await flush();

      expect(fixture.replaceCalls, isNot(const CallCount(0)));
    });

    test('edits before loading are ignored', () async {
      final fixture = _Fixture();

      await fixture.controller.rename(name: bo);

      expect(fixture.stored.containsKey('cleantimeProfiles'), isFalse);
    });
  });

  group('view', () {
    test('groups follow the unit order', () async {
      final fixture = _Fixture(
        storedValues: {'cleanTimeUnitSort': 'dmy', ..._anna},
      );

      await fixture.open();

      expect(fixture.view.groups.first, const [
        DaysAmount(days: DayCount(7)),
        MonthsAmount(months: MonthCount(4)),
        YearsAmount(years: YearCount(6)),
      ]);
      expect(fixture.view.groups.last, const [
        DaysAmount(days: DayCount(2321)),
      ]);
    });

    test('the anniversary of today is known', () async {
      final fixture = _Fixture(
        storedValues: aStoredCleantimeProfiles(
          entries: [
            aCleantimeProfile(cleanDate: september10.plusYears(years: -1)),
          ],
        ),
      );

      await fixture.open();

      expect(fixture.view.anniversaryToday, isA<OnAnniversary>());
    });

    test('views compare by value', () async {
      final fixture = _Fixture(storedValues: _anna);
      await fixture.open();

      final view = fixture.view;

      expect(view, view.withProfiles(profiles: view.profiles));
      expect(
        view.hashCode,
        view.withProfiles(profiles: view.profiles).hashCode,
      );
    });

    test('amounts hash by value', () {
      expect(
        const YearsAmount(years: YearCount(1)).hashCode,
        const YearsAmount(years: YearCount(1)).hashCode,
      );
      expect(
        const MonthsAmount(months: MonthCount(1)).hashCode,
        const MonthsAmount(months: MonthCount(1)).hashCode,
      );
      expect(
        const DaysAmount(days: DayCount(1)).hashCode,
        const DaysAmount(days: DayCount(1)).hashCode,
      );
    });
  });

  group('CleantimeHomeController', () {
    test('no stored profiles means no cards', () async {
      final fixture = _Fixture();

      expect(await fixture.openHome(), isA<NoHomeProfiles>());
    });

    test('no stored profiles saves no default', () async {
      final fixture = _Fixture();

      await fixture.openHome();

      expect(fixture.stored.containsKey('cleantimeProfiles'), isFalse);
    });

    test('stored profiles become cards', () async {
      final fixture = _Fixture(storedValues: _annaAndBo);

      final home = await fixture.openHome();

      expect(
        home,
        HomeProfiles(
          entries: [
            aCleantimeProfile(),
            aCleantimeProfile(name: bo),
          ],
          today: september10,
        ),
      );
      expect(home.hashCode, isA<int>());
    });
  });

  group('CleantimeTexts', () {
    test('a single year is singular', () {
      final english = CleantimeTexts.of(language: Language.english);

      expect(english.years(years: const YearCount(1)).text, '1 year');
    });

    test('several months are plural', () {
      final english = CleantimeTexts.of(language: Language.english);

      expect(english.months(months: const MonthCount(2)).text, '2 months');
    });

    test('a single day is singular', () {
      final english = CleantimeTexts.of(language: Language.english);

      expect(english.days(days: const DayCount(1)).text, '1 day');
    });

    test('anniversaries read their amount', () {
      final english = CleantimeTexts.of(language: Language.english);

      expect(
        english.anniversaryText(anniversary: Anniversary.fixed[4]).text,
        '6 months',
      );
      expect(
        english.anniversaryText(anniversary: Anniversary.fixed[6]).text,
        '1 year',
      );
    });

    test('the home breakdown lists every unit', () {
      final english = CleantimeTexts.of(language: Language.english);

      final breakdown = english.homeBreakdown(
        breakdown: const YearsMonthsDays(
          years: YearCount(6),
          months: MonthCount(4),
          days: DayCount(7),
        ),
      );

      expect(breakdown.text, '6 years, 4 months, 7 days');
    });
  });
}

final CleantimeProfile _carl = aCleantimeProfile(
  name: const ProfileName('Carl'),
);

final CleantimeProfile _defaultProfile = aCleantimeProfile(
  name: const ProfileName('Profil 1'),
  cleanDate: september10,
);

final Map<String, String> _anna = aStoredCleantimeProfiles(
  entries: [aCleantimeProfile()],
);

final Map<String, String> _annaAndBo = aStoredCleantimeProfiles(
  entries: [
    aCleantimeProfile(),
    aCleantimeProfile(name: bo),
  ],
);

final Map<String, String> _annaAndCarlWithCarlActive = aStoredCleantimeProfiles(
  entries: [aCleantimeProfile(), _carl],
  active: const ProfileIndex(1),
);

final class _Fixture {
  factory _Fixture({Map<String, String> storedValues = const {}}) =>
      _Fixture._(harness: cleantimeHarness(storedValues: storedValues));

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  LoadResult<CleantimeView> get state =>
      _harness.read(cleantimeControllerProvider);

  CleantimeController get controller =>
      _harness.read(cleantimeControllerProvider.notifier);

  CleantimeView get view => switch (state) {
    Loaded(:final value) => value,
    Loading() || Failed() => throw StateError('not loaded'),
  };

  List<CleantimeProfile> get saved =>
      switch (const CleantimeProfilesCodec().decodeProfiles(
        text: stored['cleantimeProfiles'] ?? '',
      )) {
        Ok(:final value) => value,
        Err() => const [],
      };

  Map<String, String> get stored => _harness.storage.snapshot;

  CallCount get replaceCalls => _harness.notifications.replaceCalls;

  Future<CleantimeController> open() async {
    final subscription = _harness.container.listen(
      cleantimeControllerProvider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    await flush();
    return controller;
  }

  Future<HomeCleantime> openHome() async {
    final subscription = _harness.container.listen(
      cleantimeHomeProvider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    await flush();
    return switch (_harness.read(cleantimeHomeProvider)) {
      Loaded(:final value) => value,
      Loading() || Failed() => throw StateError('not loaded'),
    };
  }
}
