@Tags(['widget'])
library;

import 'package:feature_meetings_map/feature_meetings_map.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/misc.dart';

void main() {
  setUpAll(loadNaFonts);

  group('without a maps key', () {
    testWidgets('shows "Map unavailable" without a key', (tester) async {
      await _Fixture.open(tester: tester, maps: _Maps.unavailable);

      expect(find.text('Kortet er ikke tilgængeligt'), findsOneWidget);
      await expectAccessible(tester);
      await expectGolden(finder: goldenTarget, name: 'map_unavailable');
    });

    testWidgets('does not ask for the location', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        maps: _Maps.unavailable,
      );

      expect(fixture.locationCalls, const CallCount(0));
    });
  });

  group('drawing the map', () {
    testWidgets('keeps the map area empty while placing the camera', (
      tester,
    ) async {
      await _Fixture.open(tester: tester, delivery: const FixNever());

      expect(find.byKey(const Key('map-placing')), findsOneWidget);
      expect(find.byKey(const Key('map-surface-mimic')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'map_placing');
    });

    testWidgets('draws the surface with the pins of the first search', (
      tester,
    ) async {
      await _Fixture.open(
        tester: tester,
        spots: const [
          MeetingSpot(id: MeetingId(1), point: _nearFallback),
          MeetingSpot(id: MeetingId(2), point: _nearFallback),
        ],
      );

      expect(find.byKey(const Key('map-marker-pin-1')), findsOneWidget);
      expect(find.text('red 1,2'), findsOneWidget);
      await expectAccessible(tester);
    });

    testWidgets('shows my location on the surface', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.myLocation, MyLocationLayer.shown);
    });
  });

  group('place search', () {
    testWidgets('lists suggestions under the field', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.typePlace(query: const PlaceQuery('Aar'));

      expect(find.byKey(_firstSuggestion), findsOneWidget);
      expect(find.text('Aarhus C, Aarhus, Denmark'), findsOneWidget);
      await expectAccessible(tester);
      await expectGolden(finder: goldenTarget, name: 'map_suggestions');
    });

    testWidgets('picking a suggestion moves to the place', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.typePlace(query: const PlaceQuery('Aar'));

      await fixture.tapKey(key: _firstSuggestion);

      expect(find.byKey(const Key('place-suggestions')), findsNothing);
      expect(find.text('place Aarhus, Denmark'), findsOneWidget);
      expect(fixture.moves, [
        MapCamera(target: aarhusPlace.point, zoom: MapZoom.place),
      ]);
    });
  });

  group('failure', () {
    testWidgets('shows the failure over the map', (tester) async {
      await _Fixture.open(
        tester: tester,
        spots: _oneSpot,
        search: _Search.failsOnce,
      );

      expect(find.byKey(_failed), findsOneWidget);
      await expectAccessible(tester);
      await expectGolden(finder: goldenTarget, name: 'map_failed');
    });

    testWidgets('retry shows the pins', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: _oneSpot,
        search: _Search.failsOnce,
      );

      await fixture.tapKey(key: const Key('map-search-retry'));

      expect(find.byKey(_failed), findsNothing);
      expect(find.byKey(const Key('map-marker-pin-1')), findsOneWidget);
    });
  });

  group('meeting details', () {
    testWidgets('a pin tap opens the meeting details', (tester) async {
      final fixture = await _Fixture.open(tester: tester, spots: _spot115);

      await fixture.tapKey(key: _pin115);

      expect(find.byKey(_details), findsOneWidget);
      expect(find.byKey(const Key('meeting-card-115')), findsOneWidget);
    });

    testWidgets('closing the details dismisses them', (tester) async {
      final fixture = await _Fixture.open(tester: tester, spots: _spot115);
      await fixture.tapKey(key: _pin115);

      await fixture.tapKey(key: const Key('meeting-details-close'));

      expect(find.byKey(_details), findsNothing);
    });
  });
}

const GeoPoint _nearFallback = GeoPoint(
  latitude: Latitude(55.48),
  longitude: Longitude(8.47),
);

const List<MeetingSpot> _oneSpot = [
  MeetingSpot(id: MeetingId(1), point: _nearFallback),
];

const List<MeetingSpot> _spot115 = [
  MeetingSpot(id: MeetingId(115), point: _nearFallback),
];

const Key _firstSuggestion = Key('place-suggestion-0');
const Key _failed = Key('map-search-failed');
const Key _pin115 = Key('map-marker-pin-115');
const Key _details = Key('meeting-details');

enum _Maps { available, unavailable }

enum _Search { answers, failsOnce }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
    required MapSurfaceMimic map,
  }) : _tester = tester,
       _harness = harness,
       _map = map;

  final WidgetTester _tester;
  final TestContainer _harness;
  final MapSurfaceMimic _map;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Maps maps = _Maps.available,
    FixDelivery delivery = const FixAtOnce(fix: NoFix()),
    List<MeetingSpot> spots = const [],
    _Search search = _Search.answers,
  }) async {
    final map = MapSurfaceMimic(
      camera: const MapCamera(
        target: GeoPoint.searchFallback,
        zoom: MapZoom.initial,
      ),
    );
    final harness = TestContainer.build(
      extra: <Override>[
        mapAvailabilityProvider.overrideWithValue(switch (maps) {
          _Maps.available => MapsAvailable(surface: map.surface),
          _Maps.unavailable => const MapsUnavailable(),
        }),
      ],
    );
    addTearDown(harness.dispose);
    harness.geolocation.delivery = delivery;
    harness.meetingSearch.spots = Ok(value: spots);
    switch (search) {
      case _Search.answers:
        break;
      case _Search.failsOnce:
        harness.meetingSearch.queueSpots(
          result: const Err(error: NetworkFailure(detail: 'offline')),
        );
    }
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(
        child: SizedBox(
          height: 560,
          child: ColoredBox(
            color: NaColors.light.background,
            child: const MapSearchBody(),
          ),
        ),
      ),
    );
    return _Fixture._(tester: tester, harness: harness, map: map);
  }

  CallCount get locationCalls => _harness.geolocation.calls;

  MyLocationLayer get myLocation => _map.myLocation;

  List<MapCamera> get moves => _map.moves;

  Future<void> typePlace({required PlaceQuery query}) async {
    await _tester.enterText(find.byType(EditableText), query.value);
    _harness.time.advance(by: const Duration(milliseconds: 300));
    await _tester.pumpAndSettle();
  }

  Future<void> tapKey({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }
}
