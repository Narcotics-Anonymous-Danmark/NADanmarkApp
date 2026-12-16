@Tags(['acceptance'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/cleantime.dart';
import '../support/meetings.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Profiles', () {
    testWidgets('First open creates the default profile', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.selected, 'Profile 1');
      expect(fixture.saved, [_defaultProfile]);
      expect(fixture.activeIndex, '0');
    });

    testWidgets('Active profile is restored', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [
          aCleantimeProfile(),
          aCleantimeProfile(name: bo),
        ],
        active: const ProfileIndex(1),
      );

      expect(fixture.selected, 'Bo');
    });

    testWidgets('Unreadable profiles fall back to the default', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {'cleantimeProfiles': '"oops"'},
      );

      expect(fixture.selected, 'Profile 1');
      expect(fixture.saved.single.cleanDate, _september10);
    });

    testWidgets('Stored active index is clamped', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [
          aCleantimeProfile(),
          aCleantimeProfile(name: bo),
        ],
        active: const ProfileIndex(7),
      );

      expect(fixture.selected, 'Bo');
    });
  });

  group('Requirement: Profile management', () {
    testWidgets('Add makes the new profile active', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [aCleantimeProfile(name: bo)],
      );

      await fixture.add(name: anna);

      expect(fixture.selected, 'Anna');
      expect(fixture.saved.last, aCleantimeProfile(cleanDate: _september10));
      expect(fixture.activeIndex, '1');
    });

    testWidgets('Rename keeps the date', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [aCleantimeProfile()],
      );

      await fixture.tap(key: renameProfile);
      expect(find.text('Rename profile'), findsOneWidget);
      expect(fixture.enteredName, 'Anna');
      await fixture.enterName(name: bo);
      await fixture.confirm();

      expect(fixture.selected, 'Bo');
      expect(fixture.saved, [aCleantimeProfile(name: bo)]);
    });

    testWidgets('Deleting the last profile recreates the default', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [aCleantimeProfile()],
      );

      await fixture.tap(key: deleteProfile);
      expect(find.text('Are you sure?'), findsOneWidget);
      await fixture.confirm();

      expect(fixture.saved, [_defaultProfile]);
    });

    testWidgets('Deleting selects the first profile', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [
          aCleantimeProfile(),
          aCleantimeProfile(name: bo),
          aCleantimeProfile(name: carl),
        ],
        active: const ProfileIndex(2),
      );

      await fixture.tap(key: deleteProfile);
      await fixture.confirm();

      expect(fixture.saved.map((profile) => profile.name), [anna, bo]);
      expect(fixture.selected, 'Anna');
    });

    testWidgets('Selecting a profile from the list', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [
          aCleantimeProfile(),
          aCleantimeProfile(name: bo),
        ],
      );

      await fixture.tap(key: profileSelector);
      await pickProfile(tester, bo);

      expect(fixture.selected, 'Bo');
      expect(fixture.activeIndex, '1');
    });

    testWidgets('Blank names cannot be saved', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.add(name: const ProfileName('   '));

      expect(find.byType(NaTextInputSheet), findsOneWidget);
      expect(fixture.saved, hasLength(1));
    });

    testWidgets('Cancelling delete keeps the profile', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [aCleantimeProfile()],
      );

      await fixture.tap(key: deleteProfile);
      await fixture.cancel();

      expect(fixture.saved, [aCleantimeProfile()]);
      expect(fixture.selected, 'Anna');
    });
  });

  group('Requirement: Clean date picker', () {
    testWidgets('Future dates are not selectable', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tap(key: dateField);
      await fixture.turn(wheel: DateWheel.day, steps: const WheelSteps(15));
      await fixture.confirm();

      expect(fixture.saved.single.cleanDate, _september10);
      expect(find.text('10 Sep 2026'), findsOneWidget);
    });

    testWidgets('Changing the date recalculates', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.changeDate(
        from: _september10,
        to: const LocalDate(year: 2020, month: 1, day: 15),
      );

      expect(
        fixture.saved.single.cleanDate,
        const LocalDate(year: 2020, month: 1, day: 15),
      );
      expect(fixture.values(group: const CardGroup(3)), ['2430 days']);
      expect(fixture.values(group: const CardGroup(1)), [
        '6 years',
        '7 months',
        '26 days',
      ]);
    });

    testWidgets('Cancelling the picker keeps the date', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [aCleantimeProfile()],
      );

      await fixture.tap(key: dateField);
      await fixture.turn(wheel: DateWheel.year, steps: const WheelSteps(-3));
      await fixture.cancel();

      expect(fixture.saved, [aCleantimeProfile()]);
      expect(find.text('03 May 2020'), findsOneWidget);
    });

    testWidgets('Date is shown in the app language', (tester) async {
      await _Fixture.open(
        tester: tester,
        language: _Language.danish,
        profiles: [aCleantimeProfile()],
      );

      expect(find.text('03 maj 2020'), findsOneWidget);
    });
  });

  group('Requirement: Clean time breakdowns', () {
    testWidgets('Breakdown for a known date', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        today: const LocalDate(year: 2026, month: 3, day: 1),
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2023, month: 1, day: 31),
          ),
        ],
      );

      expect(fixture.values(group: const CardGroup(1)), [
        '3 years',
        '1 month',
        '1 day',
      ]);
      expect(fixture.values(group: const CardGroup(2)), [
        '37 months',
        '1 day',
      ]);
      expect(fixture.values(group: const CardGroup(3)), ['1125 days']);
      expect(find.text('- OR -'), findsNWidgets(2));
    });

    testWidgets('Singular units', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [_Fixture.cleanFor(days: const DayCount(1))],
      );

      expect(fixture.values(group: const CardGroup(3)), ['1 day']);
    });

    testWidgets('Units return to plural', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [_Fixture.cleanFor(days: const DayCount(1))],
      );

      await fixture.changeDate(
        from: _Fixture.daysAgo(days: const DayCount(1)),
        to: _Fixture.daysAgo(days: const DayCount(2)),
      );

      expect(fixture.values(group: const CardGroup(3)), ['2 days']);
    });

    testWidgets('Month-end clean date', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        today: const LocalDate(year: 2024, month: 2, day: 29),
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2023, month: 8, day: 31),
          ),
        ],
      );

      expect(fixture.values(group: const CardGroup(1)), [
        '0 years',
        '6 months',
        '0 days',
      ]);
    });

    testWidgets('Clean date after today', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2026, month: 9, day: 12),
          ),
        ],
      );

      expect(fixture.values(group: const CardGroup(1)), [
        '0 years',
        '0 months',
        '0 days',
      ]);
      expect(fixture.values(group: const CardGroup(2)), [
        '0 months',
        '0 days',
      ]);
      expect(fixture.values(group: const CardGroup(3)), ['0 days']);
    });
  });

  group('Requirement: Anniversary detection and key tag', () {
    testWidgets('One year shows the year tag', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        language: _Language.danish,
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2025, month: 9, day: 10),
          ),
        ],
      );

      expect(_Fixture.inCleanday(matching: find.text('1 år')), findsOneWidget);
      expect(
        fixture.keyTag,
        'packages/feature_cleantime/assets/keytags/da/1-year.png',
      );
    });

    testWidgets('Key tag follows the language', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [_Fixture.cleanFor(days: const DayCount(30))],
      );

      expect(
        _Fixture.inCleanday(matching: find.text('30 days')),
        findsOneWidget,
      );
      expect(
        fixture.keyTag,
        'packages/feature_cleantime/assets/keytags/en/30-days.png',
      );
    });

    testWidgets('Multi-year anniversary', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2021, month: 9, day: 10),
          ),
        ],
      );

      expect(
        _Fixture.inCleanday(matching: find.text('5 years')),
        findsOneWidget,
      );
      expect(fixture.keyTag, endsWith('/en/x-years.png'));
    });

    testWidgets('Month end is not an anniversary a day late', (tester) async {
      await _Fixture.open(
        tester: tester,
        today: const LocalDate(year: 2024, month: 2, day: 29),
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2023, month: 2, day: 28),
          ),
        ],
      );

      expect(find.byKey(cleandayCard), findsNothing);
    });

    testWidgets('No anniversary', (tester) async {
      await _Fixture.open(
        tester: tester,
        profiles: [_Fixture.cleanFor(days: const DayCount(45))],
      );

      expect(find.byKey(cleandayCard), findsNothing);
    });
  });

  group('Requirement: Unit order setting', () {
    testWidgets('Days first', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {'cleanTimeUnitSort': 'dmy'},
        profiles: [aCleantimeProfile()],
      );

      expect(fixture.titles(group: const CardGroup(1)), [
        'Clean days',
        'Clean months',
        'Clean years',
      ]);
      expect(fixture.titles(group: const CardGroup(2)), [
        'Clean days',
        'Clean months',
      ]);
    });
  });

  group('Requirement: Anniversary notifications', () {
    testWidgets('Notifications are rescheduled from scratch', (tester) async {
      final recent = _Fixture.daysAgo(days: const DayCount(10));
      final old = _september10.plusYears(years: -4).plusDays(days: -200);

      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        profiles: [
          aCleantimeProfile(cleanDate: recent),
          aCleantimeProfile(name: bo, cleanDate: old),
        ],
      );

      expect(
        fixture.scheduled.map((entry) => entry.id.value),
        List.generate(10, (index) => index + 1),
      );
      expect(
        fixture.scheduled.map((entry) => entry.at).toSet(),
        {
          ...UpcomingAnniversary.within(cleanDate: recent, today: _september10),
          ...UpcomingAnniversary.within(cleanDate: old, today: _september10),
        }.map((upcoming) => tenOClock(upcoming.date)).toSet(),
      );
      expect(
        fixture.scheduled.map((entry) => entry.at.utc),
        fixture.scheduled.map((entry) => entry.at.utc).toList()..sort(),
      );
    });

    testWidgets('Notification text is localised', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        profiles: [_Fixture.cleanFor(days: const DayCount(80))],
      );

      final ninety = fixture.scheduled.first;

      expect(ninety.title, const NotificationTitle('Cleanday - Anna'));
      expect(ninety.body, const NotificationBody('Congratulations on 90 days'));
    });

    testWidgets('Danish notification text', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        language: _Language.danish,
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2025, month: 10, day: 1),
          ),
        ],
      );

      final oneYear = fixture.scheduled.firstWhere(
        (entry) =>
            entry.at ==
            tenOClock(const LocalDate(year: 2026, month: 10, day: 1)),
      );

      expect(oneYear.title, const NotificationTitle('Mærkedag - Anna'));
      expect(oneYear.body, const NotificationBody('Tillykke med 1 år'));
    });

    testWidgets('Nothing to schedule', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        permission: NotificationPermission.undetermined,
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2030, month: 1, day: 1),
          ),
        ],
      );

      expect(fixture.replaceCalls, isNot(const CallCount(0)));
      expect(fixture.scheduled, isEmpty);
      expect(fixture.promptCalls, const CallCount(0));
    });

    testWidgets('Passed time today is skipped', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        profiles: [
          aCleantimeProfile(
            cleanDate: const LocalDate(year: 2026, month: 8, day: 11),
          ),
        ],
      );

      final first = fixture.scheduled.first;

      expect(
        first.at,
        tenOClock(const LocalDate(year: 2026, month: 10, day: 10)),
      );
      expect(first.body, const NotificationBody('Congratulations on 60 days'));
      expect(
        fixture.scheduled.map((entry) => entry.at),
        isNot(contains(tenOClock(_september10))),
      );
    });

    testWidgets('Editing a date reschedules', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        profiles: [_Fixture.cleanFor(days: const DayCount(2))],
      );
      final before = fixture.replaceCalls;

      await fixture.changeDate(
        from: _Fixture.daysAgo(days: const DayCount(2)),
        to: _Fixture.daysAgo(days: const DayCount(5)),
      );

      expect(fixture.replaceCalls, isNot(before));
      expect(
        fixture.scheduled.first.at,
        tenOClock(_Fixture.daysAgo(days: const DayCount(5)).plusDays(days: 30)),
      );
    });

    testWidgets('Language change reschedules', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: settingsPath,
        language: _Language.danish,
        profiles: [_Fixture.cleanFor(days: const DayCount(80))],
      );

      await chooseOption(
        tester: tester,
        row: const Key('settings-language'),
        option: 'Engelsk',
      );

      expect(
        fixture.scheduled.first.body,
        const NotificationBody('Congratulations on 90 days'),
      );
    });

    testWidgets('At most 64 notifications', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        profiles: List.generate(
          10,
          (index) => aCleantimeProfile(
            name: ProfileName('P$index'),
            cleanDate: _september10,
          ),
        ),
      );

      expect(fixture.scheduled, hasLength(64));
      expect(fixture.scheduled.last.id, const NotificationId(64));
      expect(fixture.scheduled.map((entry) => entry.at).toSet(), hasLength(7));
    });

    testWidgets('Permission refused', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        permission: NotificationPermission.undetermined,
        prompt: NotificationPrompt.refuse,
        profiles: [_Fixture.cleanFor(days: const DayCount(10))],
      );

      expect(fixture.scheduled, isEmpty);
      expect(fixture.promptCalls, const CallCount(1));
      expect(fixture.values(group: const CardGroup(3)), ['10 days']);
    });
  });

  group('Requirement: Home cleantime cards', () {
    testWidgets('Home card content', (tester) async {
      await _Fixture.open(
        tester: tester,
        location: homePath,
        language: _Language.danish,
        profiles: [aCleantimeProfile()],
      );

      expect(find.text('Anna'), findsOneWidget);
      expect(find.text('6 år, 4 måneder, 7 dage'), findsOneWidget);
      expect(find.text('03. maj 2020'), findsOneWidget);
    });

    testWidgets('Card opens the calculator', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        profiles: [aCleantimeProfile()],
      );

      await fixture.tap(key: const Key('home-cleantime-card-0'));

      expect(find.byKey(profileSelector), findsOneWidget);
      expect(fixture.selected, 'Anna');
    });

    testWidgets('One card per profile', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: homePath,
        profiles: [
          aCleantimeProfile(),
          aCleantimeProfile(name: bo),
        ],
      );

      await fixture.swipeCarousel();

      expect(find.text('Bo'), findsOneWidget);
    });

    testWidgets('No profiles, no carousel', (tester) async {
      final fixture = await _Fixture.open(tester: tester, location: homePath);

      expect(find.byKey(homeCarousel), findsNothing);
      expect(find.text('Just for today'), findsWidgets);
      expect(fixture.stored.containsKey('cleantimeProfiles'), isFalse);
    });
  });
}

const LocalDate _september10 = LocalDate(year: 2026, month: 9, day: 10);

final CleantimeProfile _defaultProfile = aCleantimeProfile(
  name: const ProfileName('Profile 1'),
  cleanDate: _september10,
);

enum _Language {
  english(stored: inEnglish),
  danish(stored: inDanish)
  ;

  const _Language({required this.stored});

  final Map<String, String> stored;
}

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    List<CleantimeProfile> profiles = const [],
    ProfileIndex active = const ProfileIndex(0),
    Map<String, String> stored = const {},
    _Language language = _Language.english,
    LocalDate today = _september10,
    RoutePath location = cleantimePath,
    NotificationPermission permission = NotificationPermission.granted,
    NotificationPrompt prompt = NotificationPrompt.grant,
  }) async {
    final app = await pumpCleantime(
      tester: tester,
      storedValues: {
        ...stored,
        ...switch (profiles) {
          [] => const <String, String>{},
          List() => storedProfiles(entries: profiles, active: active),
        },
      },
      language: language.stored,
      today: today,
      location: location,
      permission: permission,
      prompt: prompt,
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  static LocalDate daysAgo({required DayCount days}) =>
      daysBefore(today: _september10, days: days);

  static CleantimeProfile cleanFor({required DayCount days}) =>
      aCleantimeProfile(cleanDate: daysAgo(days: days));

  static Finder inCleanday({required Finder matching}) =>
      find.descendant(of: find.byKey(cleandayCard), matching: matching);

  String get selected => selectedProfileName(_tester);

  List<CleantimeProfile> get saved => savedProfiles(_app);

  String get activeIndex => savedActive(_app);

  Map<String, String> get stored => _app.storage.snapshot;

  String get enteredName =>
      _tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  String get keyTag => keyTagAsset(_tester);

  List<PlannedNotification> get scheduled => _app.notifications.scheduled;

  CallCount get replaceCalls => _app.notifications.replaceCalls;

  CallCount get promptCalls => _app.notifications.promptCalls;

  List<String> values({required CardGroup group}) =>
      groupValues(_tester, group);

  List<String> titles({required CardGroup group}) =>
      groupTitles(_tester, group);

  Future<void> tap({required Key key}) => tapKey(_tester, key);

  Future<void> confirm() => confirmDialog(_tester);

  Future<void> cancel() => cancelDialog(_tester);

  Future<void> enterName({required ProfileName name}) =>
      enterProfileName(_tester, name);

  Future<void> add({required ProfileName name}) =>
      addNamedProfile(_tester, name);

  Future<void> turn({required DateWheel wheel, required WheelSteps steps}) =>
      turnWheel(tester: _tester, wheel: wheel, steps: steps);

  Future<void> changeDate({required LocalDate from, required LocalDate to}) =>
      pickDate(tester: _tester, from: from, to: to);

  Future<void> swipeCarousel() async {
    await _tester.fling(find.byKey(homeCarousel), const Offset(-400, 0), 1000);
    await _tester.pumpAndSettle();
  }
}
