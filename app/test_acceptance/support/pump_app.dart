import 'package:adapter_assets/adapter_assets.dart';
import 'package:adapter_bmlt/adapter_bmlt.dart';
import 'package:adapter_jft/adapter_jft.dart';
import 'package:adapter_places/adapter_places.dart';
import 'package:adapter_wordpress/adapter_wordpress.dart';
import 'package:dio/dio.dart';
import 'package:feature_meetings_map/feature_meetings_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_app/app/na_danmark_app.dart';
import 'package:na_app/app/na_router.dart';
import 'package:na_app/composition/app_startup.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

final class AppHarness {
  const AppHarness({required this.container, required this.systemPops});

  final TestContainer container;
  final List<String> systemPops;

  KeyValueStoreMimic get storage => container.storage;

  RecordingEventBus get events => container.events;

  ExternalLinksMimic get links => container.links;

  GeolocationMimic get geolocation => container.geolocation;

  NotificationsMimic get notifications => container.notifications;

  AudioEngineMimic get engine => container.engine;

  MediaSessionMimic get session => container.session;

  GoogleCastMimic get googleCast => container.googleCast;

  AirPlayMimic get airPlay => container.airPlay;

  TestTime get time => container.time;

  Future<void> dispose() => container.dispose();
}

const testBmltEndpoints = BmltEndpoints(
  denmark: BmltBaseUrl(
    'https://denmark.test/main_server/client_interface/json/',
  ),
  tomato: BmltBaseUrl('https://tomato.test/main_server/client_interface/json/'),
);

const testPlacesEndpoints = PlacesEndpoints(
  base: PlacesBaseUrl('https://places.test/maps/api/place/'),
  key: MapsApiKey('test-key'),
);

const MapCamera fallbackCamera = MapCamera(
  target: GeoPoint.searchFallback,
  zoom: MapZoom.initial,
);

const testWordPressEndpoints = WordPressEndpoints(
  base: WordPressBaseUrl('https://wordpress.test'),
  credentials: BasicAuth(credentials: BasicCredentials('test:test')),
);

TestContainer realJftContainer({
  Map<String, String> storedValues = const {},
  LegacyStoreRead legacyStore = const LegacyStoreAbsent(),
  AppInfo appInfo = testAppInfo,
  TestTime? time,
  BmltServerMimic? bmlt,
  WordPressMimic? wordpress,
  WordPressEndpoints wordpressEndpoints = testWordPressEndpoints,
  MapSurfaceMimic? map,
  PlacesServerMimic? places,
  MapAvailabilityChoice maps = MapAvailabilityChoice.available,
  AirPlayRoute airPlay = const AirPlayUnsupported(),
}) => TestContainer.buildAt(
  time: time ?? TestTime.copenhagen(startAt: anInstant()),
  airPlay: airPlay,
  storedValues: storedValues,
  legacyStore: legacyStore,
  appInfo: appInfo,
  meetingPorts: MeetingPortBinding.supplied,
  wordpress: WordPressBinding.supplied,
  places: PlacesBinding.supplied,
  extra: [
    ...placesOverrides(
      dio: Dio()..httpClientAdapter = places ?? PlacesServerMimic(),
      endpoints: testPlacesEndpoints,
    ),
    mapAvailabilityProvider.overrideWithValue(switch (maps) {
      MapAvailabilityChoice.available => MapsAvailable(
        surface: (map ?? MapSurfaceMimic(camera: fallbackCamera)).surface,
      ),
      MapAvailabilityChoice.unavailable => const MapsUnavailable(),
    }),
    ...bmltOverrides(
      dio: Dio()..httpClientAdapter = bmlt ?? BmltServerMimic(),
      endpoints: testBmltEndpoints,
    ),
    ...wordpressOverrides(
      dio: Dio()..httpClientAdapter = wordpress ?? WordPressMimic(),
      endpoints: wordpressEndpoints,
    ),
  ],
);

enum AppSettle { idle, frames }

enum MapAvailabilityChoice { available, unavailable }

Future<AppHarness> pumpApp({
  required WidgetTester tester,
  TestContainer? container,
  BmltServerMimic? bmlt,
  String initialLocation = '/home',
  AppSettle settleWith = AppSettle.idle,
}) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final harness = container ?? realJftContainer(bmlt: bmlt);
  final systemPops = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'SystemNavigator.pop') {
        systemPops.add(call.method);
      }
      return null;
    },
  );
  harness.jft.outcome = await tester
      .runAsync(
        () => AssetJftSource(bundle: RepoAssetBundle.locate()).load(),
      )
      .then(
        (loaded) => loaded ?? const Err(error: UnavailableFailure(what: 'jft')),
      );
  await loadBundledLibrary(tester: tester, harness: harness);
  await AppStartup(container: harness.container).run();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: NaDanmarkApp(
        router: createRouter(initialLocation: initialLocation),
      ),
    ),
  );
  switch (settleWith) {
    case AppSettle.idle:
      await settle(tester);
    case AppSettle.frames:
      await pumpFrames(tester);
  }
  return AppHarness(container: harness, systemPops: systemPops);
}

Future<void> loadBundledLibrary({
  required WidgetTester tester,
  required TestContainer harness,
}) async {
  final bundle = RepoAssetBundle.locate();
  final books = AssetAudiobooks(bundle: bundle);
  for (final book in AudiobookId.values) {
    harness.audiobooks.serve(
      book: book,
      outcome: await tester
          .runAsync(() => books.load(book: book))
          .then(
            (loaded) =>
                loaded ?? Err(error: UnavailableFailure(what: book.name)),
          ),
    );
  }
  harness.readings.outcome = await tester
      .runAsync(() => AssetReadings(bundle: bundle).load())
      .then(
        (loaded) =>
            loaded ?? const Err(error: UnavailableFailure(what: 'readings')),
      );
}

Future<void> pumpFrames(WidgetTester tester) async {
  for (var frame = 0; frame < 6; frame += 1) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump();
  await tester.pumpAndSettle();
}

Finder inPage(Finder matching) =>
    find.descendant(of: find.byType(NaPageFrame), matching: matching);

Finder pageText(String text) => inPage(find.text(text));

Finder inMenu(Finder matching) =>
    find.descendant(of: find.byType(NaSideMenu), matching: matching);

Future<void> scrollPageTo(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(
      target,
      200,
      scrollable: inPage(find.byType(Scrollable)),
    );

Future<void> openMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('menu-button')));
  await tester.pumpAndSettle();
}

Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      const MethodCall('popRoute'),
    ),
    (data) {},
  );
  await tester.pumpAndSettle();
}

Future<void> chooseOption({
  required WidgetTester tester,
  required Key row,
  required String option,
}) async {
  await tester.tap(find.byKey(row));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Finder inPopover(Finder matching) => find.descendant(
  of: find.byKey(const Key('formats-popover')),
  matching: matching,
);

Finder inCard(int id, Finder matching) => find.descendant(
  of: find.byKey(Key('meeting-card-$id')),
  matching: matching,
);

Future<void> openMunicipality(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(Key('municipality-row-$name')));
  await tester.pumpAndSettle();
}

Future<void> toggleDay(WidgetTester tester, String weekday) async {
  await tester.tap(find.byKey(Key('meeting-section-$weekday')));
  await tester.pumpAndSettle();
}

enum NudgeDirection { up, down }

Future<void> nudgeThumb({
  required WidgetTester tester,
  required String label,
  required NudgeDirection direction,
  required int times,
}) async {
  final handle = tester.ensureSemantics();
  for (final _ in List.filled(times, 0)) {
    switch (direction) {
      case NudgeDirection.up:
        tester.semantics.increase(find.semantics.byLabel(label));
      case NudgeDirection.down:
        tester.semantics.decrease(find.semantics.byLabel(label));
    }
    await tester.pump();
  }
  handle.dispose();
}
