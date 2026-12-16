@Tags(['unit'])
library;

import 'package:feature_meetings/feature_meetings.dart';
import 'package:feature_meetings_map/feature_meetings_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('map stages', () {
    test('placing the camera compares by value', () {
      expect(const PlacingCamera(), const PlacingCamera());
      expect(const PlacingCamera().hashCode, const PlacingCamera().hashCode);
      expect(const PlacingCamera(), isNot(_drawnShown));
    });

    test('a drawn map compares by its camera and location layer', () {
      const drawn = MapDrawn(
        initial: _fallbackCamera,
        myLocation: MyLocationLayer.shown,
      );

      expect(_drawnShown, drawn);
      expect(_drawnShown.hashCode, drawn.hashCode);
      expect(
        _drawnShown,
        isNot(
          const MapDrawn(
            initial: _fallbackCamera,
            myLocation: MyLocationLayer.hidden,
          ),
        ),
      );
    });

    test('a drawn map prints its location layer', () {
      expect(_drawnShown.toString(), contains('shown'));
    });
  });

  group('details requests', () {
    test('compare by ids and ticket', () {
      final ticket = DetailsTicket();
      final ids = MeetingIds(ids: const [MeetingId(1)]);
      final request = DetailsFor(meetings: ids, ticket: ticket);
      final same = DetailsFor(meetings: ids, ticket: ticket);

      expect(request, same);
      expect(request.hashCode, same.hashCode);
      expect(
        request,
        isNot(DetailsFor(meetings: ids, ticket: DetailsTicket())),
      );
    });

    test('no details compares by value', () {
      final ids = MeetingIds(ids: const [MeetingId(1)]);

      expect(const NoDetails(), const NoDetails());
      expect(const NoDetails().hashCode, const NoDetails().hashCode);
      expect(
        const NoDetails(),
        isNot(DetailsFor(meetings: ids, ticket: DetailsTicket())),
      );
    });
  });

  group('map search states', () {
    test('compare by value', () {
      final searched = MapSearchState(
        stage: const PlacingCamera(),
        markers: const [],
        status: MapSearchStatus.searched,
        details: const NoDetails(),
      );
      final same = MapSearchState(
        stage: const PlacingCamera(),
        markers: const [],
        status: MapSearchStatus.searched,
        details: const NoDetails(),
      );

      expect(searched, same);
      expect(searched.hashCode, same.hashCode);
      expect(
        searched,
        isNot(
          MapSearchState(
            stage: const PlacingCamera(),
            markers: const [],
            status: MapSearchStatus.failed,
            details: const NoDetails(),
          ),
        ),
      );
    });
  });

  group('place suggestions', () {
    test('suggestions compare by their predictions', () {
      final suggestions = Suggestions(predictions: [aarhusPlace.prediction]);
      final same = Suggestions(predictions: [aarhusPlace.prediction]);

      expect(suggestions, same);
      expect(suggestions.hashCode, same.hashCode);
      expect(suggestions, isNot(const NoSuggestions()));
    });

    test('no suggestions differ from empty suggestions', () {
      expect(const NoSuggestions(), const NoSuggestions());
      expect(const NoSuggestions().hashCode, const NoSuggestions().hashCode);
      expect(const NoSuggestions(), isNot(Suggestions(predictions: const [])));
    });

    test('place search states compare by query', () {
      const state = PlaceSearchState(
        query: PlaceQuery('Aar'),
        suggestions: NoSuggestions(),
      );
      const same = PlaceSearchState(
        query: PlaceQuery('Aar'),
        suggestions: NoSuggestions(),
      );

      expect(state, same);
      expect(state.hashCode, same.hashCode);
      expect(
        state,
        isNot(
          const PlaceSearchState(
            query: PlaceQuery('Ode'),
            suggestions: NoSuggestions(),
          ),
        ),
      );
    });
  });

  group('before the native map is created', () {
    test('an idle and a retry do not search', () async {
      final fixture = await _Fixture.open();

      fixture.controller.cameraIdle();
      await fixture.controller.retry();

      expect(fixture.spotsQueries, isEmpty);
    });

    test('a marker tap opens no details', () async {
      final fixture = await _Fixture.open();

      fixture.controller.markerTapped(marker: MarkerKey.place);

      expect(fixture.state.details, const NoDetails());
    });

    test('a chosen place is kept until the map exists', () async {
      final fixture = await _Fixture.open();

      await fixture.controller.showPlace(
        description: aarhusPlace.description,
        point: aarhusPlace.point,
      );

      expect(fixture.state.markers, [
        PlaceMarker(
          description: aarhusPlace.description,
          point: aarhusPlace.point,
        ),
      ]);
    });

    test('a drawn map without a handle does not search', () async {
      final fixture = await _Fixture.open();
      await fixture.advance(by: const Duration(seconds: 10));

      fixture.controller
        ..cameraMoved(camera: _fallbackCamera)
        ..cameraIdle();
      await fixture.controller.retry();

      expect(fixture.spotsQueries, isEmpty);
    });
  });
}

const MapCamera _fallbackCamera = MapCamera(
  target: GeoPoint.searchFallback,
  zoom: MapZoom.initial,
);

const MapDrawn _drawnShown = MapDrawn(
  initial: _fallbackCamera,
  myLocation: MyLocationLayer.shown,
);

final class _Fixture {
  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  static Future<_Fixture> open() async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.geolocation.delivery = const FixNever();
    final subscription = harness.container.listen(
      mapSearchProvider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    await _flush();
    return _Fixture._(harness: harness);
  }

  MapSearchController get controller =>
      _harness.read(mapSearchProvider.notifier);

  MapSearchState get state => _harness.read(mapSearchProvider);

  List<SpotsQuery> get spotsQueries => _harness.meetingSearch.spotsQueries;

  Future<void> advance({required Duration by}) async {
    _harness.time.advance(by: by);
    await _flush();
  }

  static Future<void> _flush() async {
    for (var turn = 0; turn < 10; turn += 1) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}
