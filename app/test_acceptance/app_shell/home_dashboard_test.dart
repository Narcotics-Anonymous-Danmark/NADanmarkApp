@Tags(['acceptance'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_testing/na_testing.dart';

import '../support/cleantime.dart';
import '../support/events.dart';
import '../support/media.dart';

void main() {
  group('Requirement: Home dashboard', () {
    testWidgets('Dashboard order', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        dashboard: _Dashboard.withProfileAndEvents,
      );

      final tops = fixture.topsOf(
        keys: const [_welcome, homeCarousel, _jftCard, _eventsCarousel],
      );

      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('Narcotics Anonymous Denmark'), findsOneWidget);
      expect(find.text('Helpline: 70 20 01 85'), findsOneWidget);
    });

    testWidgets('Dashboard without profiles or events', (tester) async {
      await _Fixture.open(tester: tester, dashboard: _Dashboard.empty);

      expect(find.byKey(_welcome), findsOneWidget);
      expect(find.byKey(_jftCard), findsOneWidget);
      expect(find.byKey(homeCarousel), findsNothing);
      expect(find.byKey(_eventsCarousel), findsNothing);
    });
  });
}

const Key _welcome = Key('welcome-title');
const Key _jftCard = Key('jft-preview-card');
const Key _eventsCarousel = Key('home-events-carousel');

enum _Dashboard { withProfileAndEvents, empty }

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Dashboard dashboard,
  }) async {
    switch (dashboard) {
      case _Dashboard.withProfileAndEvents:
        await pumpEventsApp(
          tester: tester,
          location: eventsHomePath,
          wordpress: calendarOf(sampleCalendar.take(3).toList()),
          storedValues: {
            ...inEnglish,
            ...storedProfiles(entries: [aCleantimeProfile()]),
          },
        );
      case _Dashboard.empty:
        await pumpEventsApp(
          tester: tester,
          location: eventsHomePath,
          wordpress: calendarOf(const []),
        );
    }
    return _Fixture._(tester: tester);
  }

  List<double> topsOf({required List<Key> keys}) =>
      keys.map((key) => topOf(_tester, find.byKey(key)).value).toList();
}
