@Tags(['unit'])
library;

import 'dart:ui' as ui;

import 'package:adapter_google_maps/adapter_google_maps.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/fake_maps_platform.dart';
import '../support/map_events_mimic.dart';

void main() {
  group('GoogleMapSurface', () {
    testWidgets('starts at the initial camera', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(
        fixture.map.initialCameraPosition,
        cameraPositionOf(camera: _esbjerg),
      );
    });

    testWidgets('shows the location layer and its button', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.map.myLocationEnabled, isTrue);
      expect(fixture.map.myLocationButtonEnabled, isTrue);
    });

    testWidgets('shows the compass and the zoom controls', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.map.compassEnabled, isTrue);
      expect(fixture.map.zoomControlsEnabled, isTrue);
    });

    testWidgets('claims gestures eagerly', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(
        fixture.map.gestureRecognizers.single.constructor(),
        isA<EagerGestureRecognizer>(),
      );
    });

    testWidgets('reports the handle', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.handles.single, isA<GoogleMapHandle>());
    });

    testWidgets('hides the location layer without permission', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        myLocation: MyLocationLayer.hidden,
      );

      expect(fixture.map.myLocationEnabled, isFalse);
      expect(fixture.map.myLocationButtonEnabled, isFalse);
    });
  });

  group('GoogleMapSurface camera events', () {
    testWidgets('forwards camera moves', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.moveCameraThenIdle(
        position: const CameraPosition(target: LatLng(56.15, 10.2), zoom: 11),
      );

      expect(fixture.moves, [
        const MapCamera(target: _aarhus, zoom: MapZoom(11)),
      ]);
    });

    testWidgets('forwards idles', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.moveCameraThenIdle(
        position: const CameraPosition(target: LatLng(56.15, 10.2), zoom: 11),
      );

      expect(fixture.idles, const CallCount(1));
    });
  });

  group('GoogleMapSurface markers', () {
    testWidgets('draws every marker', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      expect(
        fixture.markers.map((marker) => marker.markerId.value).toSet(),
        {'pin-1', 'pin-2', 'cluster-10', 'place'},
      );
    });

    testWidgets('every marker consumes its taps', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      expect(
        fixture.markers.every((marker) => marker.consumeTapEvents),
        isTrue,
      );
    });

    testWidgets('the place marker names the place', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      expect(
        fixture.marker(key: MarkerKey.place).infoWindow.title,
        'Aarhus, Denmark',
      );
    });

    testWidgets('a cluster marker uses the cluster anchor', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      expect(
        fixture.marker(key: const MarkerKey('cluster-10')).anchor,
        MarkerIcons.clusterAnchor,
      );
    });

    testWidgets('a single pin is blue', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      expect(
        fixture.assetOf(key: const MarkerKey('pin-1')),
        MarkerAsset.blue.path,
      );
    });

    testWidgets('a shared pin is red', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      expect(
        fixture.assetOf(key: const MarkerKey('pin-2')),
        MarkerAsset.red.path,
      );
    });

    testWidgets('reports taps by key', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        markers: _sampleMarkers,
      );

      fixture.marker(key: const MarkerKey('pin-2')).onTap?.call();

      expect(fixture.taps, const [MarkerKey('pin-2')]);
    });
  });

  group('GoogleMapHandle', () {
    testWidgets('reads the visible region as bounds', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final bounds = await fixture.handle.visibleBounds();

      expect(
        bounds,
        const MapBounds(
          southWest: GeoPoint(latitude: Latitude(55), longitude: Longitude(8)),
          northEast: GeoPoint(latitude: Latitude(56), longitude: Longitude(9)),
        ),
      );
    });

    testWidgets('moves and fits the camera', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.handle.moveTo(
        camera: const MapCamera(target: _aarhus, zoom: MapZoom.place),
      );
      await fixture.handle.fit(
        bounds: const MapBounds(southWest: _aarhus, northEast: _aarhus),
      );

      expect(fixture.cameraUpdates, [
        CameraUpdate.newCameraPosition(
          const CameraPosition(target: LatLng(56.15, 10.2), zoom: 10),
        ).toJson(),
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: const LatLng(56.15, 10.2),
            northeast: const LatLng(56.15, 10.2),
          ),
          GoogleMapHandle.fitPadding,
        ).toJson(),
      ]);
    });

    testWidgets('shows info windows', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.handle.showInfo(marker: MarkerKey.place);

      expect(fixture.shownInfo, const [MarkerId('place')]);
    });

    testWidgets('toggling hides a shown info window', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.handle.showInfo(marker: MarkerKey.place);

      await fixture.handle.toggleInfo(marker: MarkerKey.place);

      expect(fixture.hiddenInfo, const [MarkerId('place')]);
    });

    testWidgets('toggling again shows it', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.handle.showInfo(marker: MarkerKey.place);

      await fixture.handle.toggleInfo(marker: MarkerKey.place);
      await fixture.handle.toggleInfo(marker: MarkerKey.place);

      expect(fixture.shownInfo, const [MarkerId('place'), MarkerId('place')]);
      expect(fixture.hiddenInfo, const [MarkerId('place')]);
    });
  });

  group('MarkerIcons', () {
    testWidgets('the same marker list is converted once', (tester) async {
      final icons = MarkerIcons(bundle: RepoAssetBundle.locate());
      final events = MapEventsMimic();

      final same = await tester.runAsync(() async {
        final first = icons.markersFor(markers: _sampleMarkers, events: events);
        final second = icons.markersFor(
          markers: _sampleMarkers,
          events: events,
        );
        await first;
        return identical(first, second);
      });

      expect(same, isTrue);
    });

    testWidgets('cluster icons keep the bucket image size', (tester) async {
      final icons = MarkerIcons(bundle: RepoAssetBundle.locate());

      final png = await tester.runAsync(
        () => icons.paintClusterPng(
          key: const ClusterIconKey(
            bucket: ClusterBucket.m3,
            meetings: MeetingCount(64),
          ),
        ),
      );
      final size = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(png ?? Uint8List(0));
        final frame = await codec.getNextFrame();
        return Size(
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        );
      });

      expect(size, const Size(66, 65));
    });
  });
}

const MapCamera _esbjerg = MapCamera(
  target: GeoPoint.searchFallback,
  zoom: MapZoom.initial,
);

const GeoPoint _aarhus = GeoPoint(
  latitude: Latitude(56.15),
  longitude: Longitude(10.2),
);

final List<MapMarker> _sampleMarkers = [
  const PinMarker(
    pin: SinglePin(id: MeetingId(1), point: _aarhus),
  ),
  PinMarker(
    pin: SharedPin(ids: const [MeetingId(2), MeetingId(3)], point: _aarhus),
  ),
  ClusterMarker(
    pins: List.generate(
      3,
      (index) => SinglePin(id: MeetingId(10 + index), point: _aarhus),
    ),
  ),
  const PlaceMarker(
    description: PlaceDescription('Aarhus, Denmark'),
    point: _aarhus,
  ),
];

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required FakeMapsPlatform platform,
    required MapEventsMimic events,
  }) : _tester = tester,
       _platform = platform,
       _events = events;

  final WidgetTester _tester;
  final FakeMapsPlatform _platform;
  final MapEventsMimic _events;

  static Future<_Fixture> open({
    required WidgetTester tester,
    List<MapMarker> markers = const [],
    MyLocationLayer myLocation = MyLocationLayer.shown,
  }) async {
    final platform = FakeMapsPlatform();
    GoogleMapsFlutterPlatform.instance = platform;
    mockPlatformViews(tester.binding.defaultBinaryMessenger);
    final events = MapEventsMimic();
    final icons = MarkerIcons(bundle: RepoAssetBundle.locate());
    await tester.runAsync(
      () => icons.markersFor(markers: markers, events: events),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GoogleMapSurface(
          icons: icons,
          initial: _esbjerg,
          myLocation: myLocation,
          markers: markers,
          events: events,
        ),
      ),
    );
    await tester.runAsync(
      () => icons.markersFor(markers: markers, events: events),
    );
    await tester.pumpAndSettle();
    return _Fixture._(tester: tester, platform: platform, events: events);
  }

  GoogleMap get map => _tester.widget<GoogleMap>(find.byType(GoogleMap));

  List<MapHandle> get handles => _events.handles;

  MapHandle get handle => _events.handles.single;

  List<MapCamera> get moves => _events.moves;

  CallCount get idles => _events.idles;

  List<MarkerKey> get taps => _events.taps;

  Set<Marker> get markers => {
    ..._platform.last.markerUpdates.expand((update) => update.markersToAdd),
  };

  List<Object> get cameraUpdates =>
      _platform.last.cameraUpdates.map((update) => update.toJson()).toList();

  List<MarkerId> get shownInfo => _platform.last.shownInfo;

  List<MarkerId> get hiddenInfo => _platform.last.hiddenInfo;

  Marker marker({required MarkerKey key}) =>
      markers.firstWhere((marker) => marker.markerId.value == key.value);

  String assetOf({required MarkerKey key}) =>
      (marker(key: key).icon as AssetMapBitmap).assetName;

  Future<void> moveCameraThenIdle({required CameraPosition position}) async {
    final mapId = _platform.maps.keys.single;
    _platform.events
      ..add(CameraMoveEvent(mapId, position))
      ..add(CameraIdleEvent(mapId));
    await _tester.pump();
  }
}
