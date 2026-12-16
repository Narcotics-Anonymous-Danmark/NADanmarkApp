@Tags(['widget'])
library;

import 'package:feature_meetings/feature_meetings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('sections', () {
    testWidgets('follow the first day', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final order = [
        Weekday.monday,
        Weekday.friday,
        Weekday.sunday,
      ].map((day) => fixture.topOf(finder: fixture.section(day: day))).toList();

      expect(order, List.of(order)..sort());
    });

    testWidgets('start collapsed with their counts', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(find.text('Mandag (2)'), findsOneWidget);
      expect(fixture.card(id: const MeetingId(2)), findsNothing);
    });

    testWidgets('collapsed match their golden and are accessible', (
      tester,
    ) async {
      await _Fixture.open(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'list_collapsed');
      await expectAccessible(tester);
    });

    testWidgets('Sunday first puts Sunday on top', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        firstDay: FirstDayOfWeek.sunday,
      );

      expect(
        fixture.topOf(finder: fixture.section(day: Weekday.sunday)),
        lessThan(fixture.topOf(finder: fixture.section(day: Weekday.monday))),
      );
    });

    testWidgets("today's section uses the highlight colour", (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        clock: _Clock.onMonday,
      );

      expect(
        fixture.toneOf(day: Weekday.monday),
        NaSectionTone.highlighted,
      );
      expect(fixture.toneOf(day: Weekday.friday), NaSectionTone.normal);
    });
  });

  group('opening sections', () {
    testWidgets('an open section is sorted by start time', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openSection(day: Weekday.monday);

      expect(
        fixture.topOf(finder: fixture.card(id: const MeetingId(3))),
        lessThan(fixture.topOf(finder: fixture.card(id: const MeetingId(2)))),
      );
    });

    testWidgets('an open section matches its golden and is accessible', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openSection(day: Weekday.monday);

      await expectGolden(finder: goldenTarget, name: 'list_expanded');
      await expectAccessible(tester);
    });

    testWidgets('one section opens at a time', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.openSection(day: Weekday.monday);

      await fixture.revealAndOpenSection(day: Weekday.friday);

      expect(fixture.card(id: const MeetingId(4)), findsOneWidget);
      expect(fixture.card(id: const MeetingId(2)), findsNothing);
    });
  });

  group('day filter', () {
    testWidgets('the day filter keeps one day', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.chooseDays(days: const [NaLabel('Fredag')]);

      expect(fixture.dayFilter, 'Fredag');
      expect(fixture.section(day: Weekday.monday), findsNothing);
      expect(find.text('Fredag (1)'), findsOneWidget);
    });

    testWidgets('a filtered list matches its golden', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.chooseDays(days: const [NaLabel('Fredag')]);

      await expectGolden(finder: goldenTarget, name: 'list_filtered');
    });

    testWidgets('several days can be selected', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.chooseDays(
        days: const [NaLabel('Fredag'), NaLabel('Mandag')],
      );

      expect(fixture.dayFilter, 'Mandag, Fredag');
      expect(fixture.section(day: Weekday.monday), findsOneWidget);
      expect(fixture.section(day: Weekday.friday), findsOneWidget);
      expect(fixture.section(day: Weekday.sunday), findsNothing);
    });

    testWidgets('cancelling the day selector keeps the filter', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pickThenCancel(day: const NaLabel('Fredag'));

      expect(fixture.section(day: Weekday.monday), findsOneWidget);
      expect(fixture.dayFilter, 'Alle dage');
    });
  });

  group('hour range', () {
    testWidgets('the label follows the drag before the debounce', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.raiseEarliestStart(steps: const _Steps(18));

      expect(find.text('Søndag (1)'), findsOneWidget);
      expect(fixture.hourRange, '18:00 – 23:59');
    });

    testWidgets('the hour range filters after the debounce', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.raiseEarliestStart(steps: const _Steps(18));

      await fixture.advance(by: const Duration(milliseconds: 350));

      expect(fixture.section(day: Weekday.sunday), findsNothing);
      expect(find.text('Mandag (1)'), findsOneWidget);
    });
  });

  group('no meetings', () {
    testWidgets('no matching meetings shows nothing found', (tester) async {
      await _Fixture.open(tester: tester, week: _Week.empty);

      expect(find.text('Intet fundet'), findsOneWidget);
    });

    testWidgets('an empty list matches its golden and is accessible', (
      tester,
    ) async {
      await _Fixture.open(tester: tester, week: _Week.empty);

      await expectGolden(finder: goldenTarget, name: 'list_empty');
      await expectAccessible(tester);
    });
  });
}

extension type const _Steps(int count) {}

enum _Week { full, empty }

enum _Clock { onThursday, onMonday }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  final WidgetTester _tester;
  final TestContainer _harness;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Week week = _Week.full,
    FirstDayOfWeek firstDay = FirstDayOfWeek.monday,
    _Clock clock = _Clock.onThursday,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    final harness = switch (clock) {
      _Clock.onThursday => TestContainer.build(),
      _Clock.onMonday => TestContainer.buildAt(
        time: TestTime.copenhagen(startAt: anInstant(day: 7)),
      ),
    };
    addTearDown(harness.dispose);
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: SingleChildScrollView(
        child: goldenFrame(
          child: ColoredBox(
            color: NaColors.light.background,
            child: MeetingList(
              listKey: const MeetingListKey('Varde'),
              meetings: switch (week) {
                _Week.full => [
                  aMeeting(
                    id: 1,
                    weekday: Weekday.sunday,
                    startTime: '11:00:00',
                  ),
                  aMeeting(
                    id: 2,
                    weekday: Weekday.monday,
                    startTime: '19:00:00',
                  ),
                  aMeeting(
                    id: 3,
                    weekday: Weekday.monday,
                    startTime: '17:30:00',
                  ),
                  aMeeting(
                    id: 4,
                    weekday: Weekday.friday,
                    startTime: '20:00:00',
                  ),
                ],
                _Week.empty => const [],
              },
              firstDay: firstDay,
            ),
          ),
        ),
      ),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  static const Key _dayFilter = Key('meeting-day-filter');

  Finder section({required Weekday day}) =>
      find.byKey(Key('meeting-section-${day.name}'));

  Finder card({required MeetingId id}) =>
      find.byKey(Key('meeting-card-${id.value}'));

  double topOf({required Finder finder}) => _tester.getTopLeft(finder).dy;

  NaSectionTone toneOf({required Weekday day}) =>
      _tester.widget<NaSectionHeader>(section(day: day)).tone;

  String get dayFilter =>
      _tester.widget<NaListRow>(find.byKey(_dayFilter)).value;

  String get hourRange =>
      _tester
          .widget<Text>(find.byKey(const Key('meeting-hour-range-label')))
          .data ??
      '';

  Future<void> openSection({required Weekday day}) async {
    await _tester.tap(section(day: day));
    await _tester.pumpAndSettle();
  }

  Future<void> revealAndOpenSection({required Weekday day}) async {
    await _tester.ensureVisible(section(day: day));
    await openSection(day: day);
  }

  Future<void> chooseDays({required List<NaLabel> days}) async {
    await _openDayFilter();
    for (final day in days) {
      await _tester.tap(_option(label: day));
    }
    await _tester.pump();
    await _tester.tap(find.byKey(const Key('na-multi-option-confirm')));
    await _tester.pumpAndSettle();
  }

  Future<void> pickThenCancel({required NaLabel day}) async {
    await _openDayFilter();
    await _tester.tap(_option(label: day));
    await _tester.tap(find.byKey(const Key('na-multi-option-cancel')));
    await _tester.pumpAndSettle();
  }

  Future<void> raiseEarliestStart({required _Steps steps}) async {
    final handle = _tester.ensureSemantics();
    await Future.forEach(Iterable<int>.generate(steps.count), (step) async {
      _tester.semantics.increase(
        find.semantics.byLabel('Tidligste starttid'),
      );
      await _tester.pump();
    });
    handle.dispose();
  }

  Future<void> advance({required Duration by}) async {
    _harness.time.advance(by: by);
    await _tester.pumpAndSettle();
  }

  Future<void> _openDayFilter() async {
    await _tester.tap(find.byKey(_dayFilter));
    await _tester.pumpAndSettle();
  }

  Finder _option({required NaLabel label}) =>
      find.byKey(Key('na-multi-option-${label.value}'));
}
