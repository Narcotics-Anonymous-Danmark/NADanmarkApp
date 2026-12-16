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

  group('loading the meetings', () {
    testWidgets('shows one card per meeting in the returned order', (
      tester,
    ) async {
      final fixture = _Fixture(tester: tester);

      await fixture.openDetails();

      expect(fixture.queriedIds, [_twoMeetings.ids]);
      expect(fixture.shownMeetingIds, const [MeetingId(1), MeetingId(2)]);
      expect(find.text('Mødedetaljer'), findsOneWidget);
      await expectAccessible(tester);
      await expectGolden(finder: _details, name: 'meeting_details_loaded');
    });

    testWidgets('shows a spinner and the loading bar while fetching', (
      tester,
    ) async {
      final fixture = _Fixture(tester: tester)..holdMeetings();

      await fixture.startOpeningDetails();

      expect(find.byType(MeetingCard), findsNothing);
      expect(fixture.busyStarted, [BusyActivity.findingMeetings]);
      expect(
        find.descendant(of: _details, matching: find.byType(NaSpinner)),
        findsOneWidget,
      );
    });

    testWidgets('shows the meetings once fetching completes', (tester) async {
      final fixture = _Fixture(tester: tester);
      final gate = fixture.holdMeetings();
      await fixture.startOpeningDetails();

      gate.open();
      await tester.pumpAndSettle();

      expect(find.byType(MeetingCard), findsNWidgets(2));
      expect(fixture.busyEnded, [BusyActivity.findingMeetings]);
    });
  });

  group('failure', () {
    testWidgets('shows the error', (tester) async {
      final fixture = _Fixture(tester: tester, fetch: _Fetch.failsOnce);

      await fixture.openDetails();

      expect(find.text('Møderne kunne ikke hentes'), findsOneWidget);
      await expectAccessible(tester);
      await expectGolden(finder: _details, name: 'meeting_details_error');
    });

    testWidgets('a failure can be retried', (tester) async {
      final fixture = _Fixture(tester: tester, fetch: _Fetch.failsOnce);
      await fixture.openDetails();

      await fixture.tapButton(key: const Key('meeting-details-retry'));

      expect(find.byType(MeetingCard), findsNWidgets(2));
    });
  });

  group('closing', () {
    testWidgets('close dismisses the modal', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.openDetails();

      await fixture.tapButton(key: const Key('meeting-details-close'));

      expect(_details, findsNothing);
    });
  });

  group('MeetingIds', () {
    test('compare by value', () {
      final same = MeetingIds(ids: const [MeetingId(1), MeetingId(2)]);

      expect(_twoMeetings, same);
      expect(_twoMeetings.hashCode, same.hashCode);
      expect(_twoMeetings, isNot(MeetingIds(ids: const [MeetingId(2)])));
    });

    test('print their ids', () {
      expect(_twoMeetings.toString(), 'MeetingIds(1,2)');
    });
  });
}

final MeetingIds _twoMeetings = MeetingIds(
  ids: const [MeetingId(1), MeetingId(2)],
);

final Finder _details = find.byKey(const Key('meeting-details'));

enum _Fetch { succeeds, failsOnce }

final class _Fixture {
  factory _Fixture({
    required WidgetTester tester,
    _Fetch fetch = _Fetch.succeeds,
  }) {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.meetingSearch.meetings = Ok(
      value: [
        aMeeting(id: 1, weekday: Weekday.monday),
        aMeeting(id: 2, weekday: Weekday.friday),
        aMeeting(id: 3, weekday: Weekday.friday),
      ],
    );
    switch (fetch) {
      case _Fetch.succeeds:
        break;
      case _Fetch.failsOnce:
        harness.meetingSearch.queueById(
          result: const Err(error: NetworkFailure(detail: 'offline')),
        );
    }
    return _Fixture._(tester: tester, harness: harness);
  }

  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  static const Key _open = Key('open');

  final WidgetTester _tester;
  final TestContainer _harness;

  List<List<MeetingId>> get queriedIds => _harness.meetingSearch.byIdQueries;

  Iterable<MeetingId> get shownMeetingIds => _tester
      .widgetList<MeetingCard>(find.byType(MeetingCard))
      .map((card) => card.meeting.id);

  Iterable<BusyActivity> get busyStarted =>
      _harness.events.recordedOf<BusyStarted>().map((event) => event.activity);

  Iterable<BusyActivity> get busyEnded =>
      _harness.events.recordedOf<BusyEnded>().map((event) => event.activity);

  PortGate holdMeetings() => _harness.meetingSearch.holdById();

  Future<void> openDetails() async {
    await _tapOpen();
    await _tester.pumpAndSettle();
  }

  Future<void> startOpeningDetails() async {
    await _tapOpen();
    await _tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tapButton({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> _tapOpen() async {
    await pumpFeature(
      tester: _tester,
      harness: _harness,
      child: Builder(
        builder: (context) => GestureDetector(
          key: _open,
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              showMeetingDetails(context: context, meetings: _twoMeetings),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _tester.tap(find.byKey(_open));
  }
}
