import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/src/builders/domain_builders.dart';
import 'package:na_testing/src/builders/time_builders.dart';
import 'package:na_testing/src/calendar/events_feed_mimic.dart';
import 'package:na_testing/src/events/recording_event_bus.dart';
import 'package:na_testing/src/jft/jft_mimic.dart';
import 'package:na_testing/src/legacy/legacy_store_mimic.dart';
import 'package:na_testing/src/library/library_mimics.dart';
import 'package:na_testing/src/links/external_links_mimic.dart';
import 'package:na_testing/src/location/geolocation_mimic.dart';
import 'package:na_testing/src/media/airplay_mimic.dart';
import 'package:na_testing/src/media/audio_engine_mimic.dart';
import 'package:na_testing/src/media/google_cast_mimic.dart';
import 'package:na_testing/src/media/media_session_mimic.dart';
import 'package:na_testing/src/meetings/meeting_port_mimics.dart';
import 'package:na_testing/src/notifications/notifications_mimic.dart';
import 'package:na_testing/src/places/places_mimics.dart';
import 'package:na_testing/src/settings/settings_store_mimic.dart';
import 'package:na_testing/src/speaks/speaks_feed_mimic.dart';
import 'package:na_testing/src/storage/key_value_store_mimic.dart';
import 'package:na_testing/src/time/fake_clock.dart';
import 'package:na_testing/src/time/fake_scheduler.dart';
import 'package:na_testing/src/time/fake_ticker.dart';
import 'package:na_testing/src/time/test_time.dart';
import 'package:riverpod/misc.dart';
import 'package:riverpod/riverpod.dart';

enum MeetingPortBinding { portMimics, supplied }

enum WordPressBinding { portMimics, supplied }

enum PlacesBinding { portMimic, supplied }

final class TestContainer {
  TestContainer._({
    required this.container,
    required this.time,
    required this.events,
    required this.storage,
    required this.legacyStore,
    required this.jft,
    required this.links,
    required this.appInfo,
    required this.meetingSearch,
    required this.meetingFormats,
    required this.geolocation,
    required this.notifications,
    required this.engine,
    required this.session,
    required this.audiobooks,
    required this.readings,
    required this.speaksFeed,
    required this.eventsFeed,
    required this.places,
    required this.googleCast,
    required this.airPlay,
  });

  factory TestContainer.build({
    List<Override> extra = const [],
    MeetingPortBinding meetingPorts = MeetingPortBinding.portMimics,
    WordPressBinding wordpress = WordPressBinding.portMimics,
    PlacesBinding places = PlacesBinding.portMimic,
    Map<String, String> storedValues = const {},
    LegacyStoreRead legacyStore = const LegacyStoreAbsent(),
    AppInfo appInfo = testAppInfo,
    AirPlayRoute airPlay = const AirPlayUnsupported(),
  }) => TestContainer.buildAt(
    time: TestTime.copenhagen(startAt: anInstant()),
    extra: extra,
    meetingPorts: meetingPorts,
    wordpress: wordpress,
    places: places,
    storedValues: storedValues,
    legacyStore: legacyStore,
    appInfo: appInfo,
    airPlay: airPlay,
  );

  factory TestContainer.buildAt({
    required TestTime time,
    List<Override> extra = const [],
    MeetingPortBinding meetingPorts = MeetingPortBinding.portMimics,
    WordPressBinding wordpress = WordPressBinding.portMimics,
    PlacesBinding places = PlacesBinding.portMimic,
    Map<String, String> storedValues = const {},
    LegacyStoreRead legacyStore = const LegacyStoreAbsent(),
    AppInfo appInfo = testAppInfo,
    AirPlayRoute airPlay = const AirPlayUnsupported(),
  }) {
    final testTime = time;
    final events = RecordingEventBus();
    final storage = KeyValueStoreMimic(seeded: storedValues);
    final legacy = LegacyStoreMimic(read: legacyStore);
    final jft = JftMimic.calendar(calendar: aJftCalendar());
    final links = ExternalLinksMimic.opening();
    final info = appInfo;
    final meetingSearch = MeetingSearchMimic.recorded();
    final meetingFormats = MeetingFormatsMimic.recorded();
    final geolocation = GeolocationMimic(
      time: testTime,
      currentAccess: LocationAccess.granted,
      promptAnswer: PromptAnswer.grant,
      delivery: FixAtOnce(fix: Located(point: aGeoPoint())),
    );
    final notifications = NotificationsMimic(
      permission: NotificationPermission.undetermined,
      prompt: NotificationPrompt.grant,
      behaviour: ScheduleBehaviour.accept,
    );
    final engine = AudioEngineMimic(
      time: testTime,
      start: EngineStart.whenPlayed,
      reportedLength: const UnknownLength(),
    );
    final session = MediaSessionMimic();
    final audiobooks = AudiobooksMimic.synthetic();
    final readings = ReadingsMimic.synthetic();
    final speaks = SpeaksFeedMimic.sample();
    final calendar = EventsFeedMimic.sample();
    final placesMimic = PlacesMimic();
    final googleCast = GoogleCastMimic(
      startsWith: const GoogleCastNoReceivers(),
      receiverAt: Duration.zero,
    );
    final airPlayMimic = AirPlayMimic(route: airPlay);
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(FakeClock(time: testTime)),
        tickerProvider.overrideWithValue(FakeTicker(time: testTime)),
        schedulerProvider.overrideWithValue(FakeScheduler(time: testTime)),
        eventBusProvider.overrideWithValue(events),
        keyValueStorePortProvider.overrideWithValue(storage),
        settingsPortProvider.overrideWithValue(
          SettingsStoreMimic(storage: storage),
        ),
        legacyStorePortProvider.overrideWithValue(legacy),
        jftPortProvider.overrideWithValue(jft),
        externalLinksPortProvider.overrideWithValue(links),
        appInfoProvider.overrideWithValue(info),
        geolocationPortProvider.overrideWithValue(geolocation),
        notificationsPortProvider.overrideWithValue(notifications),
        audioEnginePortProvider.overrideWithValue(engine),
        mediaSessionPortProvider.overrideWithValue(session),
        googleCastPortProvider.overrideWithValue(googleCast),
        airPlayPortProvider.overrideWithValue(airPlayMimic),
        audiobooksPortProvider.overrideWithValue(audiobooks),
        readingsPortProvider.overrideWithValue(readings),
        ...switch (meetingPorts) {
          MeetingPortBinding.portMimics => [
            meetingSearchPortProvider.overrideWithValue(meetingSearch),
            meetingFormatsPortProvider.overrideWithValue(meetingFormats),
          ],
          MeetingPortBinding.supplied => const <Override>[],
        },
        ...switch (places) {
          PlacesBinding.portMimic => [
            placesPortProvider.overrideWithValue(placesMimic),
          ],
          PlacesBinding.supplied => const <Override>[],
        },
        ...switch (wordpress) {
          WordPressBinding.portMimics => [
            speaksFeedPortProvider.overrideWithValue(speaks),
            eventsFeedPortProvider.overrideWithValue(calendar),
          ],
          WordPressBinding.supplied => const <Override>[],
        },
        ...extra,
      ],
    );
    return TestContainer._(
      container: container,
      time: testTime,
      events: events,
      storage: storage,
      legacyStore: legacy,
      jft: jft,
      links: links,
      appInfo: info,
      meetingSearch: meetingSearch,
      meetingFormats: meetingFormats,
      geolocation: geolocation,
      notifications: notifications,
      engine: engine,
      session: session,
      audiobooks: audiobooks,
      readings: readings,
      speaksFeed: speaks,
      eventsFeed: calendar,
      places: placesMimic,
      googleCast: googleCast,
      airPlay: airPlayMimic,
    );
  }

  final ProviderContainer container;
  final TestTime time;
  final RecordingEventBus events;
  final KeyValueStoreMimic storage;
  final LegacyStoreMimic legacyStore;
  final JftMimic jft;
  final ExternalLinksMimic links;
  final AppInfo appInfo;
  final MeetingSearchMimic meetingSearch;
  final MeetingFormatsMimic meetingFormats;
  final GeolocationMimic geolocation;
  final NotificationsMimic notifications;
  final AudioEngineMimic engine;
  final MediaSessionMimic session;
  final AudiobooksMimic audiobooks;
  final ReadingsMimic readings;
  final SpeaksFeedMimic speaksFeed;
  final EventsFeedMimic eventsFeed;
  final PlacesMimic places;
  final GoogleCastMimic googleCast;
  final AirPlayMimic airPlay;

  T read<T>(ProviderListenable<T> provider) => container.read(provider);

  Future<void> dispose() async {
    container.dispose();
    await events.dispose();
    await engine.dispose();
    await session.dispose();
    await googleCast.dispose();
    await airPlay.dispose();
  }
}
