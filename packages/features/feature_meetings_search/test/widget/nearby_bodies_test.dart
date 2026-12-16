@Tags(['widget'])
library;

import 'package:feature_meetings_search/feature_meetings_search.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('NearbyBody', () {
    testWidgets('shows the meetings around a real position without a note', (
      tester,
    ) async {
      await _Fixture.open(
        tester: tester,
        nearby: _Nearby.mondayMeeting,
        delivery: _atAarhus,
      );

      expect(find.byKey(const Key('meeting-section-monday')), findsOneWidget);
      expect(find.byKey(const Key('nearby-location-not-set')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'nearby_loaded');
      await expectAccessible(tester);
    });

    testWidgets('discloses the default coordinates', (tester) async {
      await _Fixture.open(tester: tester, nearby: _Nearby.mondayMeeting);

      expect(find.byKey(const Key('nearby-location-not-set')), findsOneWidget);
      expect(find.text('Placeringen er ikke indstillet'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Placeringen er ikke indstillet'),
          matching: find.byType(NaErrorState),
        ),
        findsOneWidget,
      );
      await expectGolden(finder: goldenTarget, name: 'nearby_default_position');
      await expectAccessible(tester);
    });

    testWidgets('says nothing found for an empty answer', (tester) async {
      await _Fixture.open(tester: tester, delivery: _atAarhus);

      expect(find.byKey(const Key('meetings-nothing-found')), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'nearby_empty');
      await expectAccessible(tester);
    });

    testWidgets('shows nothing while waiting for the first result', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        delivery: _atAarhus,
        hold: _Hold.nearby,
      );

      expect(find.byKey(const Key('meetings-nothing-found')), findsNothing);
      expect(find.byKey(const Key('meetings-retry')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'nearby_waiting');
      await fixture.release();
    });

    testWidgets('says nothing found once the empty answer arrives', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        delivery: _atAarhus,
        hold: _Hold.nearby,
      );

      await fixture.release();

      expect(find.byKey(const Key('meetings-nothing-found')), findsOneWidget);
    });

    testWidgets('a failure offers a retry', (tester) async {
      await _Fixture.open(
        tester: tester,
        nearby: _Nearby.failingUntilRetried,
        delivery: _atAarhus,
      );

      expect(find.byKey(const Key('meetings-retry')), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'nearby_error');
      await expectAccessible(tester);
    });

    testWidgets('a failure offers a retry that recovers', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        nearby: _Nearby.failingUntilRetried,
        delivery: _atAarhus,
      );

      await fixture.retry();

      expect(find.byKey(const Key('meeting-section-monday')), findsOneWidget);
    });
  });

  group('NearbyFooter', () {
    testWidgets('the footer has its title', (tester) async {
      await _Fixture.open(tester: tester, delivery: _atAarhus);

      expect(find.text('MØDER I NÆRHEDEN'), findsOneWidget);
    });

    testWidgets('the button locates again', (tester) async {
      final fixture = await _Fixture.open(tester: tester, delivery: _atAarhus);

      await fixture.tap(key: const Key('nearby-locate'));

      expect(fixture.positionCalls, const CallCount(2));
      expect(fixture.queries, hasLength(2));
    });

    testWidgets('the slider shows the radius', (tester) async {
      final fixture = await _Fixture.open(tester: tester, delivery: _atAarhus);

      expect(fixture.slider.value, 15);
      expect(fixture.slider.label, 'Søgeradius');
      expect(find.text('Søgeradius: 15 km'), findsOneWidget);
      expect(find.text('5 km'), findsOneWidget);
      expect(find.text('50 km'), findsOneWidget);
    });

    testWidgets('the slider changes the radius', (tester) async {
      final fixture = await _Fixture.open(tester: tester, delivery: _atAarhus);

      await fixture.slideToTheEnd();

      expect(fixture.slider.value, 50);
      expect(find.text('Søgeradius: 50 km'), findsOneWidget);
      expect(fixture.radius, const RadiusChosen(radius: Km(50)));
    });

    testWidgets('the slider searches after the debounce', (tester) async {
      final fixture = await _Fixture.open(tester: tester, delivery: _atAarhus);
      await fixture.slideToTheEnd();

      await fixture.advance(by: NearbyMeetingsController.sliderDebounce);

      expect(
        fixture.queries.last,
        NearbyQuery(centre: _aarhus, radius: const Km(50)),
      );
    });
  });
}

final GeoPoint _aarhus = aGeoPoint(
  latitude: const Latitude(56.15),
  longitude: const Longitude(10.2),
);

final FixDelivery _atAarhus = FixAtOnce(fix: Located(point: _aarhus));

enum _Nearby { none, mondayMeeting, failingUntilRetried }

enum _Hold { nothing, nearby }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
    required List<PortGate> gates,
  }) : _tester = tester,
       _harness = harness,
       _gates = gates;

  static const Key _slider = Key('nearby-radius-slider');

  final WidgetTester _tester;
  final TestContainer _harness;
  final List<PortGate> _gates;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Nearby nearby = _Nearby.none,
    FixDelivery delivery = const FixAtOnce(fix: NoFix()),
    _Hold hold = _Hold.nothing,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.geolocation.delivery = delivery;
    harness.meetingSearch.nearby = switch (nearby) {
      _Nearby.none => const Ok(value: []),
      _Nearby.mondayMeeting => Ok(value: [_mondayMeeting()]),
      _Nearby.failingUntilRetried => const Err(
        error: NetworkFailure(detail: 'offline'),
      ),
    };
    final fixture = _Fixture._(
      tester: tester,
      harness: harness,
      gates: switch (hold) {
        _Hold.nothing => const [],
        _Hold.nearby => [harness.meetingSearch.holdNearby()],
      },
    );
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(
        child: SizedBox(
          height: 560,
          child: ColoredBox(
            color: NaColors.light.background,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: NearbyBody(firstDay: FirstDayOfWeek.monday)),
                NearbyFooter(),
              ],
            ),
          ),
        ),
      ),
    );
    return fixture;
  }

  static Meeting _mondayMeeting() => aMeeting(id: 1, weekday: Weekday.monday);

  NaSlider get slider => _tester.widget<NaSlider>(find.byKey(_slider));

  NearbyRadius get radius => _harness.read(nearbyMeetingsProvider).radius;

  CallCount get positionCalls => _harness.geolocation.positionCalls;

  List<NearbyQuery> get queries => _harness.meetingSearch.nearbyQueries;

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> retry() async {
    _harness.meetingSearch.nearby = Ok(value: [_mondayMeeting()]);
    await tap(key: const Key('meetings-retry'));
  }

  Future<void> release() async {
    for (final gate in _gates) {
      gate.open();
    }
    await _tester.pumpAndSettle();
  }

  Future<void> slideToTheEnd() async {
    final rect = _tester.getRect(find.byKey(_slider));
    await _tester.tapAt(Offset(rect.right - 13, rect.center.dy));
    await _tester.pump();
  }

  Future<void> advance({required Duration by}) async {
    _harness.time.advance(by: by);
    await _tester.pumpAndSettle();
  }
}
