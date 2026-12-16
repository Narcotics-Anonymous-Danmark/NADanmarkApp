@Tags(['acceptance'])
library;

import 'package:feature_legacy_migration/feature_legacy_migration.dart';
import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/cleantime.dart';
import '../support/meetings.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Run once, before first render', () {
    testWidgets('Marker prevents a second run', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: {'legacyMigration.completed': aStoredMigrationMarker()},
        legacyStore: LegacyStoreFound(dump: aLegacyStoreDump()),
      );

      expect(fixture.legacyReads, 0);
      expect(fixture.stored['language'], 'da');
    });

    testWidgets('No legacy database', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.stored.containsKey('legacyMigration.completed'), isTrue);
      expect(fixture.stored['language'], 'da');
      expect(fixture.stored['searchRange'], '15');
    });
  });

  group('Requirement: Keys and translation rules', () {
    testWidgets('Valid settings are copied', (tester) async {
      final fixture = await _Fixture.openDump(
        tester: tester,
        location: const RoutePath('/settings'),
        dump: const {
          'language': 'en',
          'firstday': 'su',
          'searchRange': 30,
          'cleanTimeUnitSort': 'dmy',
        },
      );

      expect(fixture.stored['language'], 'en');
      expect(fixture.stored['firstday'], 'su');
      expect(fixture.stored['searchRange'], '30');
      expect(fixture.stored['cleanTimeUnitSort'], 'dmy');
      expect(pageText('Settings'), findsOneWidget);
      expect(pageText('Default search range = 30 km'), findsOneWidget);
    });

    testWidgets('Meeting formats cache is copied', (tester) async {
      final fixture = await _Fixture.openMeetingsWithLegacyFormats(
        tester: tester,
      );
      final snapshot = fixture.cachedFormats;
      expect(snapshot.fetchedAt.epochMilliseconds, 1757500000000);
      expect(snapshot.rows.single.key, const FormatKey('ÅM'));

      await fixture.toggleMonday();

      expect(fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish), isEmpty);
      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsEnglish),
        isEmpty,
      );
    });

    testWidgets('Empty meeting formats cache is dropped', (tester) async {
      final fixture = await _Fixture.openDump(
        tester: tester,
        dump: const {
          'meeting_formats_v1': {
            'fetchedAt': 1757500000000,
            'formats': <Object?>[],
          },
        },
      );

      expect(fixture.stored.containsKey('meetingFormatsCache'), isFalse);
      expect(fixture.marker.skippedKeys, const KeyCount(1));
    });

    testWidgets('Cleantime profiles keep their calendar date', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        profiles: const [_anna2020],
      );

      expect(fixture.profiles, [aCleantimeProfile()]);
    });

    testWidgets('Picker-written clean date', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        profiles: const [
          {'name': 'Bo', 'cleandate': '2019-11-30T23:30:00.000Z'},
        ],
      );

      expect(fixture.profiles, [
        aCleantimeProfile(
          name: bo,
          cleanDate: const LocalDate(year: 2019, month: 11, day: 30),
        ),
      ]);
    });

    testWidgets('Unparseable entries are dropped', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        profiles: const [
          _anna2020,
          {'name': 'X', 'cleandate': 'soon'},
          {'name': 'Y'},
        ],
      );

      expect(fixture.profiles, [aCleantimeProfile()]);
    });

    testWidgets('Unnamed profile keeps its date', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        language: Language.danish,
        profiles: const [
          _anna2020,
          {'name': ' ', 'cleandate': '2021-01-02T00:00:00.000+01:00'},
        ],
      );

      expect(fixture.profiles, [
        aCleantimeProfile(),
        aCleantimeProfile(
          name: const ProfileName('Profil 2'),
          cleanDate: const LocalDate(year: 2021, month: 1, day: 2),
        ),
      ]);
    });

    testWidgets('Active index is clamped', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        profiles: const [_anna2020, _bo2019],
        active: const {'activeProfile': '5'},
      );

      expect(fixture.activeProfile, '1');
    });

    testWidgets('Numeric active index', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        profiles: const [_anna2020, _bo2019],
        active: const {'activeProfile': 1},
      );

      expect(fixture.activeProfile, '1');
    });

    testWidgets('Imported profiles appear in the calculator', (tester) async {
      final fixture = await _Fixture.openProfiles(
        tester: tester,
        profiles: const [_anna2020, _bo2019],
        active: const {'activeProfile': '1'},
        location: cleantimePath,
      );
      expect(fixture.selectedProfile, 'Bo');
      expect(find.text('30 Nov 2019'), findsOneWidget);

      await fixture.goHome();

      expect(find.byKey(const Key('home-cleantime-card-0')), findsOneWidget);

      await fixture.swipeCarousel();

      expect(find.byKey(const Key('home-cleantime-card-1')), findsOneWidget);
    });
  });

  group('Requirement: Failure tolerance', () {
    testWidgets('One bad value does not block the rest', (tester) async {
      final fixture = await _Fixture.openDump(
        tester: tester,
        dump: const {'cleanDateProfiles': 'oops', 'language': 'en'},
      );

      expect(fixture.stored['language'], 'en');
      expect(find.text('Narcotics Anonymous Denmark'), findsOneWidget);
      expect(fixture.stored.containsKey('cleantimeProfiles'), isFalse);
      expect(fixture.completed.skippedKeys, const KeyCount(1));
    });

    testWidgets('Corrupt database', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        legacyStore: const LegacyStoreUnreadable(detail: 'corrupt'),
      );

      expect(fixture.stored.containsKey('legacyMigration.completed'), isTrue);
      expect(find.text('Narcotics Anonymous Danmark'), findsOneWidget);
    });
  });

  group('Requirement: Idempotency and safety', () {
    testWidgets('Translation is a pure function', (tester) async {
      const translator = LegacySettingsTranslator();
      final dump = aLegacyStoreDump();
      final fixture = await _Fixture.open(tester: tester);

      final rerun = await fixture.runMigrationAgain();

      expect(
        translator.translate(dump: dump),
        translator.translate(dump: dump),
      );
      expect(rerun, const MigrationAlreadyDone());
    });
  });

  group('Requirement: Observability', () {
    testWidgets('Event after import', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/contact'),
        legacyStore: LegacyStoreFound(dump: aLegacyStoreDump()),
      );
      expect(fixture.completed.importedKeys, 4);
      expect(fixture.completed.skippedKeys, 1);

      await fixture.scrollTo(key: const Key('contact-imported-settings'));

      expect(
        find.text('Imported settings from the previous version'),
        findsOneWidget,
      );
    });
  });

  group('Requirement: Resume point import', () {
    testWidgets('Resume points and index', (tester) async {
      final fixture = await _Fixture.openDump(
        tester: tester,
        location: const RoutePath('/basic-text'),
        dump: const {
          'language': 'en',
          'mediaResume.book.basic-text': _legacyBookPoint,
          'mediaResume.speak.$_speak': {
            'trackId': _speak,
            'trackIndex': 0,
            'position': 250,
            'updatedAt': '2026-05-02T10:00:00.000Z',
          },
        },
      );

      expect(fixture.stored.containsKey('mediaResume.book.basic-text'), isTrue);
      expect(fixture.stored.containsKey('mediaResume.speak.$_speak'), isTrue);
      expect(fixture.indexOf(kind: PlaylistKind.book).points.keys, [
        const PlaylistId('basic-text'),
      ]);
      expect(fixture.indexOf(kind: PlaylistKind.speak).points.keys, [
        const PlaylistId(_speak),
      ]);
      expect(pageText('Continue listening'), findsOneWidget);
      expect(find.byKey(const Key('book-continue-4')), findsOneWidget);
    });

    testWidgets('Stale legacy index is not trusted', (tester) async {
      final fixture = await _Fixture.openDump(
        tester: tester,
        dump: const {
          'mediaResume.index.book': {'how-and-why': _legacyBookPoint},
        },
      );

      expect(
        fixture.stored.keys.where((key) => key.contains('how-and-why')),
        isEmpty,
      );
      expect(fixture.indexOf(kind: PlaylistKind.book).points, isEmpty);
    });

    testWidgets('Malformed points are skipped', (tester) async {
      final fixture = await _Fixture.openDump(
        tester: tester,
        dump: const {
          'language': 'en',
          'mediaResume.book.how-and-why': {'trackIndex': 'two', 'position': 5},
        },
      );

      expect(
        fixture.stored.containsKey('mediaResume.book.how-and-why'),
        isFalse,
      );
      expect(fixture.stored['language'], 'en');
      expect(fixture.completed.importedKeys, const KeyCount(1));
      expect(fixture.completed.skippedKeys, const KeyCount(1));
    });
  });
}

const WireObject _anna2020 = {
  'name': 'Anna',
  'cleandate': '2020-05-03T00:00:00.000+02:00',
};

const WireObject _bo2019 = {
  'name': 'Bo',
  'cleandate': '2019-11-30T00:00:00.000+01:00',
};

const WireObject _legacyBookPoint = {
  'trackId': 'u4',
  'trackIndex': 4,
  'position': 120,
  'duration': 600,
  'updatedAt': '2026-05-01T10:00:00.000Z',
};

const String _speak = 'https://x.dk/a.mp3';

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required AppHarness app,
    required BmltServerMimic bmlt,
  }) : _tester = tester,
       _app = app,
       _bmlt = bmlt;

  final WidgetTester _tester;
  final AppHarness _app;
  final BmltServerMimic _bmlt;

  static Future<_Fixture> open({
    required WidgetTester tester,
    RoutePath location = const RoutePath('/home'),
    Map<String, String> storedValues = const {},
    LegacyStoreRead legacyStore = const LegacyStoreAbsent(),
  }) async {
    final bmlt = BmltServerMimic();
    final app = await pumpApp(
      tester: tester,
      initialLocation: location.value,
      container: realJftContainer(
        storedValues: storedValues,
        legacyStore: legacyStore,
        bmlt: bmlt,
      ),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app, bmlt: bmlt);
  }

  static Future<_Fixture> openDump({
    required WidgetTester tester,
    required WireObject dump,
    RoutePath location = const RoutePath('/home'),
  }) => open(
    tester: tester,
    location: location,
    legacyStore: LegacyStoreFound(dump: LegacyStoreDumpDto.fromJson(dump)),
  );

  static Future<_Fixture> openProfiles({
    required WidgetTester tester,
    required List<WireObject> profiles,
    Language language = Language.english,
    WireObject active = const {'activeProfile': '0'},
    RoutePath location = homePath,
  }) => openDump(
    tester: tester,
    location: location,
    dump: {
      'language': language.code,
      'cleanDateProfiles': profiles,
      ...active,
    },
  );

  static Future<_Fixture> openMeetingsWithLegacyFormats({
    required WidgetTester tester,
  }) async {
    final bmlt = bmltServing(
      meetings: [aBmltMeetingDto(id: 1, weekday: 2, municipality: 'Aarhus')],
    );
    final app = await pumpMeetings(
      tester: tester,
      bmlt: bmlt,
      location: municipalityPath('Aarhus'),
      time: TestTime.copenhagen(
        startAt: Instant(DateTime.utc(2025, 9, 12, 12)),
      ),
      legacyStore: LegacyStoreFound(
        dump: aLegacyDumpWithFormats(formats: [aBmltFormatDto()]),
      ),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app, bmlt: bmlt);
  }

  Map<String, String> get stored => _app.storage.snapshot;

  int get legacyReads => _app.container.legacyStore.reads;

  List<CleantimeProfile> get profiles => savedProfiles(_app);

  String get activeProfile => savedActive(_app);

  String get selectedProfile => selectedProfileName(_tester);

  LegacyMigrationCompleted get completed =>
      _app.events.recordedOf<LegacyMigrationCompleted>().single;

  FormatsSnapshot get cachedFormats => switch (const FormatsCacheCodec().decode(
    text: stored['meetingFormatsCache'] ?? '',
  )) {
    Ok(:final value) => value,
    Err(:final error) => throw StateError('$error'),
  };

  LegacyMigrationMarker get marker =>
      switch (const MigrationMarkerCodec().decode(
        text: stored['legacyMigration.completed'] ?? '',
      )) {
        Ok(:final value) => value,
        Err(:final error) => throw StateError('$error'),
      };

  ResumeIndex indexOf({required PlaylistKind kind}) =>
      const ResumeCodec().decodeIndex(
        text: stored[kind.indexKey.name] ?? '',
        fallbackTime: _app.time.now,
      );

  List<Uri> requestsTo({required BmltEndpoint endpoint}) =>
      _bmlt.requestsTo(endpoint: endpoint);

  Future<MigrationRun> runMigrationAgain() =>
      _app.container.read(legacyMigrationProvider).runIfNeeded();

  Future<void> toggleMonday() => toggleDay(_tester, Weekday.monday.name);

  Future<void> goHome() async {
    await openMenu(_tester);
    await _tester.tap(inMenu(find.text('Home')));
    await _tester.pumpAndSettle();
  }

  Future<void> swipeCarousel() async {
    await _tester.fling(find.byKey(homeCarousel), const Offset(-400, 0), 1000);
    await _tester.pumpAndSettle();
  }

  Future<void> scrollTo({required Key key}) =>
      scrollPageTo(_tester, find.byKey(key));
}
