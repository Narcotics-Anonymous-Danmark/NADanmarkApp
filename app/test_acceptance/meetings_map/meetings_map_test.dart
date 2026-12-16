@Tags(['acceptance'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/map.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Initial camera', () {
    testWidgets('Position arrives in time', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        delivery: const FixAfter(
          delay: Duration(seconds: 3),
          fix: Located(point: _aarhus),
        ),
        settleWith: AppSettle.frames,
      );
      final status = fixture.status;

      await fixture.waitThenSettle(by: const Duration(seconds: 3));

      expect(status, 'Locating…');
      expect(fixture.builtAt, const [
        MapCamera(target: _aarhus, zoom: MapZoom.initial),
      ]);
      expect(fixture.myLocation, MyLocationLayer.shown);
    });

    testWidgets('Position times out', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        delivery: const FixNever(),
        settleWith: AppSettle.frames,
      );

      await fixture.waitFrames(by: const Duration(seconds: 9));
      expect(fixture.builtAt, isEmpty);
      await fixture.waitThenSettle(by: const Duration(seconds: 1));

      expect(fixture.builtAt, const [fallbackCamera]);
    });

    testWidgets('No permission draws immediately', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        access: LocationAccess.askable,
      );

      expect(fixture.builtAt, const [fallbackCamera]);
      expect(fixture.myLocation, MyLocationLayer.hidden);
      expect(fixture.permissionRequests, const CallCount(0));
    });
  });

  group('Requirement: Initial search', () {
    testWidgets('First search runs on map ready', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final request = fixture.spotRequests.single;

      expect(request.queryParameters['lat_val'], '55.476224');
      expect(request.queryParameters['long_val'], '8.4606976');
    });
  });

  group('Requirement: Auto radius', () {
    testWidgets('Radius follows the visible region', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        viewport: _Viewport.fortyKmTall,
      );

      expect(
        fixture.spotRequests.single.queryParameters['geo_width_km'],
        '22',
      );
    });

    testWidgets('Pins query carries the exact parameters', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        viewport: _Viewport.fortyKmTall,
      );

      expect(
        fixture.spotRequests.single.toString(),
        '$tomatoBase?switcher=GetSearchResults'
        '&data_field_key=longitude,latitude,id_bigint&geo_width_km=22'
        '&long_val=8.4606976&lat_val=55.476224'
        '&sort_keys=longitude,latitude&callingApp=bmlt_search_3_ionic',
      );
    });
  });

  group('Requirement: Re-search on camera move', () {
    testWidgets('Small pan keeps pins', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(1)]),
        viewport: _Viewport.fortyKmTall,
      );

      await fixture.moveTo(
        camera: MapCamera(
          target: north(GeoPoint.searchFallback, km: 1),
          zoom: MapZoom.initial,
        ),
      );

      expect(fixture.spotRequests, hasLength(1));
      expect(marker('pin-1'), findsOneWidget);
    });

    testWidgets('Large pan re-searches', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(1)]),
        viewport: _Viewport.fortyKmTall,
        hold: _Hold.spotsOnceOpen,
      );

      await fixture.moveWhileSearching(
        camera: MapCamera(
          target: north(GeoPoint.searchFallback, km: 3),
          zoom: MapZoom.initial,
        ),
      );
      expect(fixture.spotRequests, hasLength(2));
      expect(
        fixture.spotRequests.last.queryParameters['lat_val'],
        '${north(GeoPoint.searchFallback, km: 3).latitude.value}',
      );
      expect(marker('pin-1'), findsNothing);
      expect(fixture.status, 'Finding meetings…');
      await fixture.releaseSpots();

      expect(marker('pin-1'), findsOneWidget);
    });

    testWidgets('Zooming out re-searches', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      final far = north(GeoPoint.searchFallback, km: 200);

      await fixture.moveTo(
        camera: MapCamera(target: far, zoom: const MapZoom(10)),
      );
      expect(fixture.spotRequests, hasLength(2));
      await fixture.moveTo(
        camera: MapCamera(target: far, zoom: const MapZoom(9)),
      );

      expect(fixture.spotRequests, hasLength(3));
    });
  });

  group('Requirement: Pins for visible meetings', () {
    testWidgets('Co-located meetings become one red pin', (tester) async {
      await _Fixture.open(
        tester: tester,
        viewport: _Viewport.denmark,
        spots: spotRows([
          spot(1, 55.6761, 12.5683),
          spot(2, 55.6762, 12.5683),
          spot(3, 55.6761, 12.5684),
        ]),
      );

      expect(markerText('red 1,2,3'), findsOneWidget);
    });

    testWidgets('Distinct meetings get blue pins', (tester) async {
      await _Fixture.open(
        tester: tester,
        viewport: _Viewport.denmark,
        spots: spotRows([spot(1, 55.6761, 12.5683), spot(2, 55.6806, 12.5683)]),
      );

      expect(markerText('blue 1'), findsOneWidget);
      expect(markerText('blue 2'), findsOneWidget);
    });

    testWidgets('Meetings outside the view are skipped', (tester) async {
      await _Fixture.open(
        tester: tester,
        viewport: _Viewport.denmark,
        spots: spotRows([spot(1, 55.6761, 12.5683), spot(2, 59.9, 10.75)]),
      );

      expect(marker('pin-1'), findsOneWidget);
      expect(marker('pin-2'), findsNothing);
    });

    testWidgets('Rows without coordinates are skipped', (tester) async {
      await _Fixture.open(
        tester: tester,
        viewport: _Viewport.denmark,
        spots: spotRows([
          aBmltSpotDto(id: 1, latitude: ''),
          aBmltSpotDto(id: 2, latitude: 'x'),
          spot(3, 55.6761, 12.5683),
        ]),
      );

      expect(marker('pin-1'), findsNothing);
      expect(marker('pin-2'), findsNothing);
      expect(marker('pin-3'), findsOneWidget);
    });
  });

  group('Requirement: Clustering', () {
    testWidgets('Three close pins cluster', (tester) async {
      await _Fixture.open(tester: tester, spots: _threeClose);

      expect(markerText('cluster m1 3'), findsOneWidget);
      expect(marker('pin-1'), findsNothing);
    });

    testWidgets('Two close pins stay pins', (tester) async {
      await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(1, northKm: 0.2), spotNear(2, northKm: 0.4)]),
      );

      expect(marker('pin-1'), findsOneWidget);
      expect(marker('pin-2'), findsOneWidget);
    });

    testWidgets('Cluster label counts meetings', (tester) async {
      await _Fixture.open(
        tester: tester,
        spots: spotRows([
          spotNear(1, northKm: 0.2),
          spotNear(2, northKm: 0.4),
          spotNear(7, northKm: 0.6),
          spotNear(8, northKm: 0.6),
          spotNear(9, northKm: 0.6),
        ]),
      );

      expect(markerText('cluster m1 5'), findsOneWidget);
    });

    testWidgets('Tapping a cluster zooms into it', (tester) async {
      final fixture = await _Fixture.open(tester: tester, spots: _threeClose);

      await fixture.tap(finder: marker('cluster-1'));

      expect(fixture.fits, [
        MapBounds(
          southWest: north(GeoPoint.searchFallback, km: 0.2),
          northEast: north(GeoPoint.searchFallback, km: 0.6),
        ),
      ]);
      expect(detailsModal, findsNothing);
    });

    testWidgets('No clusters from zoom 15', (tester) async {
      final fixture = await _Fixture.open(tester: tester, spots: _threeClose);

      await fixture.moveTo(
        camera: const MapCamera(
          target: GeoPoint.searchFallback,
          zoom: MapZoom.clusteringLimit,
        ),
      );

      expect(fixture.spotRequests, hasLength(1));
      expect(marker('pin-1'), findsOneWidget);
      expect(marker('pin-2'), findsOneWidget);
      expect(marker('pin-3'), findsOneWidget);
    });
  });

  group('Requirement: Tap pin opens details', () {
    testWidgets('Blue pin opens one meeting', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(115)]),
      );

      await fixture.tap(finder: marker('pin-115'));

      expect(detailsModal, findsOneWidget);
      expect(find.byKey(const Key('meeting-card-115')), findsOneWidget);
    });

    testWidgets('Red pin opens all co-located meetings', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(115), spotNear(351)]),
      );

      await fixture.tap(finder: marker('pin-115'));

      expect(find.byKey(const Key('meeting-card-115')), findsOneWidget);
      expect(find.byKey(const Key('meeting-card-351')), findsOneWidget);
    });
  });

  group('Requirement: Places search', () {
    testWidgets('Predictions appear while typing', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.searchPlace(query: const PlaceQuery('Aarh'));

      expect(
        find.descendant(
          of: suggestion(0),
          matching: find.text('Aarhus, Denmark'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: suggestion(1),
          matching: find.text('Aarhus C, Aarhus, Denmark'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Autocomplete waits for typing to pause', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.type(query: const PlaceQuery('A'));
      await fixture.type(query: const PlaceQuery('Aa'));
      await fixture.type(query: const PlaceQuery('Aar'));
      await fixture.waitForTypingPause();

      final requests = fixture.autocompleteRequests;
      expect(requests, hasLength(1));
      expect(requests.single.queryParameters['input'], 'Aar');
      expect(requests.single.queryParameters['language'], 'en');
    });

    testWidgets('Selecting a place moves the camera', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.searchPlace(query: const PlaceQuery('Aarh'));

      await fixture.tap(finder: suggestion(0));

      expect(markerText('place Aarhus, Denmark'), findsOneWidget);
      expect(fixture.moves, [
        MapCamera(target: aarhusPlace.point, zoom: MapZoom.place),
      ]);
      expect(suggestion(0), findsNothing);
      expect(fixture.infoWindows[MarkerKey.place], InfoWindowState.shown);
      expect(fixture.spotRequests, hasLength(2));
    });

    testWidgets('Clearing the field clears the predictions', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.searchPlace(query: const PlaceQuery('Aarh'));
      expect(suggestion(0), findsOneWidget);

      await fixture.clearSearch();

      expect(suggestion(0), findsNothing);
    });

    testWidgets('Tapping the place marker toggles its info window', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.searchPlace(query: const PlaceQuery('Aarh'));
      await fixture.tap(finder: suggestion(0));

      await fixture.tap(finder: marker('place'));

      expect(fixture.infoToggles, const [MarkerKey.place]);
      expect(fixture.infoWindows[MarkerKey.place], InfoWindowState.hidden);
      expect(detailsModal, findsNothing);
    });
  });

  group('Requirement: API key configuration', () {
    testWidgets('Missing key degrades gracefully', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        maps: MapAvailabilityChoice.unavailable,
      );
      expect(pageText('Map unavailable'), findsOneWidget);
      expect(fixture.geolocationCalls, const CallCount(0));
      expect(fixture.bmltRequests, isEmpty);

      await fixture.openSettingsFromMenu();

      expect(pageText('Settings'), findsWidgets);
    });
  });

  group('Requirement: Map search failure', () {
    testWidgets('Failure shows an error over the map', (tester) async {
      await _Fixture.open(tester: tester, spots: const BmltUnreachable());

      expect(pageText('The meetings could not be loaded'), findsOneWidget);
      expect(find.byKey(const Key('map-search-retry')), findsOneWidget);
      expect(loadingBarFinder(), findsNothing);
    });

    testWidgets('Try again searches the current camera', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: const BmltUnreachable(),
      );
      fixture.serve(
        endpoint: BmltEndpoint.spots,
        reply: spotRows([spotNear(1)]),
      );

      await fixture.tap(finder: find.byKey(const Key('map-search-retry')));

      expect(marker('pin-1'), findsOneWidget);
      expect(pageText('The meetings could not be loaded'), findsNothing);
      expect(
        fixture.spotRequests.map((uri) => uri.queryParameters['lat_val']),
        ['55.476224', '55.476224'],
      );
    });
  });

  group('Requirement: Newest map search wins', () {
    testWidgets('Older pins result is discarded', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(1)]),
        settleWith: AppSettle.frames,
        hold: _Hold.spotsOnceOpen,
      );
      await fixture.settleApp();
      expect(fixture.spotRequests, hasLength(1));
      fixture.serve(
        endpoint: BmltEndpoint.spots,
        reply: spotRows([spotNear(2, northKm: 40)]),
      );

      await fixture.moveTo(
        camera: MapCamera(
          target: north(GeoPoint.searchFallback, km: 40),
          zoom: MapZoom.initial,
        ),
      );
      expect(marker('pin-2'), findsOneWidget);
      await fixture.releaseSpots();

      expect(marker('pin-2'), findsOneWidget);
      expect(marker('pin-1'), findsNothing);
    });
  });

  group('Requirement: Leaving the map', () {
    testWidgets('Leaving during a search hides the loader', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        settleWith: AppSettle.frames,
        hold: _Hold.spotsOnceOpen,
      );
      await fixture.moveWhileSearching(
        camera: MapCamera(
          target: north(GeoPoint.searchFallback, km: 300),
          zoom: MapZoom.initial,
        ),
      );
      expect(loadingBarFinder(), findsOneWidget);

      await fixture.leaveForSettingsWhileSearching();
      expect(loadingBarFinder(), findsNothing);
      await fixture.releaseSpots();

      expect(loadingBarFinder(), findsNothing);
    });
  });

  group('Requirement: Meeting details modal', () {
    testWidgets('Modal shows all co-located meetings', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(115), spotNear(351)]),
      );
      fixture.serve(
        endpoint: BmltEndpoint.byId,
        reply: BmltRows.meetings(
          meetings: [aBmltMeetingDto(id: 351), aBmltMeetingDto(id: 115)],
        ),
      );

      await fixture.tap(finder: marker('pin-115'));

      expect(fixture.shownCardKeys, ['meeting-card-351', 'meeting-card-115']);
    });

    testWidgets('By-id query carries every id', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(123), spotNear(456)]),
      );

      await fixture.tap(finder: marker('pin-123'));

      expect(
        fixture.byIdRequests.single.toString(),
        '$tomatoBase?switcher=GetSearchResults'
        '&meeting_ids%5B%5D=123&meeting_ids%5B%5D=456',
      );
    });

    testWidgets('Close dismisses the modal', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(115)]),
      );
      await fixture.tap(finder: marker('pin-115'));

      await fixture.tap(finder: find.byKey(const Key('meeting-details-close')));

      expect(detailsModal, findsNothing);
      expect(marker('pin-115'), findsOneWidget);
      expect(fixture.builtAt, hasLength(1));
      expect(fixture.spotRequests, hasLength(1));
    });

    testWidgets('Failed details can be retried', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        spots: spotRows([spotNear(115)]),
      );
      fixture.serve(
        endpoint: BmltEndpoint.byId,
        reply: const BmltUnreachable(),
      );
      await fixture.tap(finder: marker('pin-115'));
      expect(
        find.descendant(
          of: detailsModal,
          matching: find.text('The meetings could not be loaded'),
        ),
        findsOneWidget,
      );
      fixture.serve(
        endpoint: BmltEndpoint.byId,
        reply: BmltRows.meetings(meetings: [aBmltMeetingDto()]),
      );

      await fixture.tap(finder: find.byKey(const Key('meeting-details-retry')));

      expect(find.byKey(const Key('meeting-card-115')), findsOneWidget);
    });
  });
}

const GeoPoint _aarhus = GeoPoint(
  latitude: Latitude(56.15),
  longitude: Longitude(10.2),
);

final BmltRows _threeClose = spotRows([
  spotNear(1, northKm: 0.2),
  spotNear(2, northKm: 0.4),
  spotNear(3, northKm: 0.6),
]);

enum _Viewport { fromZoom, fortyKmTall, denmark }

enum _Hold { none, spotsOnceOpen }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required MapApp subject,
    required List<BmltHeld> held,
  }) : _tester = tester,
       _subject = subject,
       _held = held;

  final WidgetTester _tester;
  final MapApp _subject;
  final List<BmltHeld> _held;

  static Future<_Fixture> open({
    required WidgetTester tester,
    BmltReply spots = const BmltNoResults(),
    LocationAccess access = LocationAccess.granted,
    FixDelivery delivery = const FixAtOnce(fix: NoFix()),
    _Viewport viewport = _Viewport.fromZoom,
    MapAvailabilityChoice maps = MapAvailabilityChoice.available,
    AppSettle settleWith = AppSettle.idle,
    _Hold hold = _Hold.none,
  }) async {
    final subject = await pumpMap(
      tester: tester,
      spots: spots,
      access: access,
      delivery: delivery,
      viewport: switch (viewport) {
        _Viewport.fromZoom => const ViewportFromZoom(),
        _Viewport.fortyKmTall => ViewportFixed(bounds: farLeftAt(km: 20)),
        _Viewport.denmark => const ViewportFixed(bounds: denmark),
      },
      maps: maps,
      settleWith: settleWith,
    );
    final held = switch (hold) {
      _Hold.none => <BmltHeld>[],
      _Hold.spotsOnceOpen => [
        subject.bmlt.hold(endpoint: BmltEndpoint.spots),
      ],
    };
    return _Fixture._(tester: tester, subject: subject, held: held);
  }

  String get status =>
      _tester.widget<NaIndeterminateBar>(loadingBarFinder()).statusText;

  List<MapCamera> get builtAt => _subject.map.builtAt;

  List<MapCamera> get moves => _subject.map.moves;

  List<MapBounds> get fits => _subject.map.fits;

  List<MarkerKey> get infoToggles => _subject.map.infoToggles;

  Map<MarkerKey, InfoWindowState> get infoWindows => _subject.map.infoWindows;

  MyLocationLayer get myLocation => _subject.map.myLocation;

  CallCount get permissionRequests => _subject.app.geolocation.requestCalls;

  CallCount get geolocationCalls => _subject.app.geolocation.calls;

  List<Uri> get spotRequests =>
      _subject.bmlt.requestsTo(endpoint: BmltEndpoint.spots);

  List<Uri> get byIdRequests =>
      _subject.bmlt.requestsTo(endpoint: BmltEndpoint.byId);

  List<Uri> get bmltRequests => _subject.bmlt.requests;

  List<Uri> get autocompleteRequests =>
      _subject.places.requestsTo(endpoint: PlacesEndpoint.autocomplete);

  Iterable<String> get shownCardKeys => _tester
      .widgetList(
        find.descendant(
          of: detailsModal,
          matching: find.byWidgetPredicate(
            (widget) => _cardKeyOf(widget: widget).startsWith('meeting-card-'),
          ),
        ),
      )
      .map((widget) => _cardKeyOf(widget: widget));

  void serve({required BmltEndpoint endpoint, required BmltReply reply}) =>
      _subject.bmlt.serve(endpoint: endpoint, reply: reply);

  Future<void> settleApp() => settle(_tester);

  Future<void> waitThenSettle({required Duration by}) async {
    _subject.app.time.advance(by: by);
    await settle(_tester);
  }

  Future<void> waitFrames({required Duration by}) async {
    _subject.app.time.advance(by: by);
    await pumpFrames(_tester);
  }

  Future<void> moveTo({required MapCamera camera}) =>
      moveMap(_tester, _subject, camera);

  Future<void> moveWhileSearching({required MapCamera camera}) =>
      moveMapWhileSearching(_tester, _subject, camera);

  Future<void> releaseSpots() async {
    for (final held in _held) {
      held.release();
    }
    await settle(_tester);
  }

  Future<void> tap({required Finder finder}) async {
    await _tester.tap(finder);
    await settle(_tester);
  }

  Future<void> type({required PlaceQuery query}) =>
      typePlace(_tester, _subject, query.value);

  Future<void> waitForTypingPause() => pauseTyping(_tester, _subject);

  Future<void> searchPlace({required PlaceQuery query}) async {
    await type(query: query);
    await waitForTypingPause();
  }

  Future<void> clearSearch() async {
    await _tester.tap(find.byKey(const Key('na-search-clear')));
    await _tester.pump();
  }

  Future<void> openSettingsFromMenu() async {
    await openMenu(_tester);
    await tap(finder: find.byKey(const Key('menu-settings')));
  }

  Future<void> leaveForSettingsWhileSearching() async {
    await _tester.tap(find.byKey(const Key('menu-button')));
    await pumpFrames(_tester);
    await _tester.tap(find.byKey(const Key('menu-settings')));
    await pumpFrames(_tester);
    await settle(_tester);
  }

  static String _cardKeyOf({required Widget widget}) => switch (widget.key) {
    ValueKey<String>(:final value) => value,
    Key() || null => '',
  };
}
