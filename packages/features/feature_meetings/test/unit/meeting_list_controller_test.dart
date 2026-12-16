@Tags(['unit'])
library;

import 'package:feature_meetings/feature_meetings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('filters', () {
    test('starts with all days, the whole day and nothing open', () {
      final fixture = _Fixture();

      expect(fixture.view, MeetingListView.initial);
    });

    test('selecting a day filters to that day', () {
      final fixture = _Fixture();

      fixture.controller.selectDay(
        day: DayFilter.of(weekdays: const {Weekday.friday}),
      );

      expect(
        fixture.view.day,
        DayFilter.of(weekdays: const {Weekday.friday}),
      );
    });
  });

  group('hour range', () {
    test('dragging moves only the draft hours', () {
      final fixture = _Fixture();

      fixture.controller
        ..dragHours(hours: _lateEvening)
        ..dragHours(hours: _evening);

      expect(fixture.view.draftHours, _evening);
      expect(fixture.view.hours, HourRange.wholeDay);
    });

    test('the hour range waits for 350 ms after the last change', () {
      final fixture = _Fixture();
      fixture.controller
        ..dragHours(hours: _lateEvening)
        ..dragHours(hours: _evening);

      fixture.time.advance(by: const Duration(milliseconds: 349));

      expect(fixture.view.hours, HourRange.wholeDay);
    });

    test('the hour range applies 350 ms after the last change', () {
      final fixture = _Fixture();
      fixture.controller
        ..dragHours(hours: _lateEvening)
        ..dragHours(hours: _evening);

      fixture.time
        ..advance(by: const Duration(milliseconds: 349))
        ..advance(by: const Duration(milliseconds: 1));

      expect(fixture.view.hours, _evening);
    });
  });

  group('sections', () {
    test('toggling opens a section', () {
      final fixture = _Fixture();

      fixture.controller.toggle(weekday: Weekday.monday);

      expect(
        fixture.view.expansionOf(weekday: Weekday.monday),
        SectionExpansion.expanded,
      );
    });

    test('opening another section closes the first', () {
      final fixture = _Fixture();

      fixture.controller
        ..toggle(weekday: Weekday.monday)
        ..toggle(weekday: Weekday.tuesday);

      expect(
        fixture.view.expansionOf(weekday: Weekday.monday),
        SectionExpansion.collapsed,
      );
      expect(
        fixture.view.expansionOf(weekday: Weekday.tuesday),
        SectionExpansion.expanded,
      );
    });

    test('toggling the open section closes it again', () {
      final fixture = _Fixture();

      fixture.controller
        ..toggle(weekday: Weekday.monday)
        ..toggle(weekday: Weekday.tuesday)
        ..toggle(weekday: Weekday.tuesday);

      expect(fixture.view.open, const NoSectionOpen());
    });
  });

  group('collaborators', () {
    test('opening a list asks for the format definitions', () async {
      final fixture = _Fixture();

      await Future<void>.delayed(Duration.zero);

      expect(fixture.formatFetches, 1);
    });

    test('today comes from the clock', () {
      final harness = TestContainer.buildAt(
        time: TestTime.copenhagen(startAt: anInstant(day: 9)),
      );
      addTearDown(harness.dispose);

      expect(harness.read(todayProvider), Weekday.wednesday);
    });
  });

  group('values', () {
    test('list views with an open section compare by value', () {
      expect(
        MeetingListView.initial.withOpen(open: _mondayOpen),
        MeetingListView.initial.withOpen(open: _mondayOpen),
      );
    });

    test('views and open sections hash apart', () {
      expect(
        {
          MeetingListView.initial.hashCode,
          _mondayOpen.hashCode,
          const NoSectionOpen().hashCode,
        },
        hasLength(3),
      );
    });
  });
}

const HourRange _evening = HourRange(
  lower: HourOfDay(18),
  upper: HourOfDay(20),
);

const HourRange _lateEvening = HourRange(
  lower: HourOfDay(17),
  upper: HourOfDay(23),
);

const SectionOpen _mondayOpen = SectionOpen(weekday: Weekday.monday);

final class _Fixture {
  factory _Fixture() {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    final subscription = harness.container.listen(
      meetingListProvider(_key),
      (previous, next) {},
    );
    addTearDown(subscription.close);
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  static const MeetingListKey _key = MeetingListKey('Aarhus');

  final TestContainer _harness;

  MeetingListController get controller =>
      _harness.read(meetingListProvider(_key).notifier);

  MeetingListView get view => _harness.read(meetingListProvider(_key));

  int get formatFetches => _harness.meetingFormats.calls;

  TestTime get time => _harness.time;
}
