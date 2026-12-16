@Tags(['unit'])
library;

import 'package:feature_settings/feature_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/misc.dart';

void main() {
  group('before loading', () {
    test('the settings are not loaded', () {
      final fixture = _Fixture();

      expect(fixture.state, const SettingsNotLoaded());
    });

    test('the current language cannot be read', () {
      final fixture = _Fixture();

      expect(() => fixture.language, throwsA(isA<ProviderException>()));
    });
  });

  group('loading', () {
    test('exposes the stored values', () async {
      final fixture = _Fixture(storedValues: const {'language': 'en'});

      await fixture.load();

      expect(fixture.language, Language.english);
    });

    test('persists the resolved values', () async {
      final fixture = _Fixture(storedValues: const {'language': 'en'});

      await fixture.load();

      expect(fixture.stored['firstday'], 'mo');
    });

    test('publishes no events', () async {
      final fixture = _Fixture(storedValues: const {'language': 'en'});

      await fixture.load();

      expect(fixture.events.recorded, isEmpty);
    });
  });

  group('changing settings', () {
    test('persists every change', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.changeEverything();

      expect(fixture.stored, {
        'language': 'en',
        'firstday': 'su',
        'cleanTimeUnitSort': 'dmy',
        'searchRange': '30',
      });
    });

    test('publishes one settings change per change', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.changeEverything();

      expect(fixture.events.recordedOf<SettingsChanged>(), hasLength(4));
    });

    test('publishes one language change', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.changeEverything();

      expect(fixture.events.recordedOf<LanguageChanged>(), hasLength(1));
    });

    test('exposes the changed settings', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.changeEverything();

      expect(
        fixture.current,
        aSettings(
          language: Language.english,
          firstDayOfWeek: FirstDayOfWeek.sunday,
          cleanTimeUnitOrder: CleanTimeUnitOrder.daysMonthsYears,
          searchRadiusKm: 30,
        ),
      );
    });
  });

  group('storage failure', () {
    test('is surfaced as unsaved', () async {
      final fixture = _Fixture(
        storedValues: const {'language': 'en'},
        writes: WriteBehaviour.fail,
      );

      await fixture.load();

      expect(fixture.state, isA<SettingsUnsaved>());
    });

    test('keeps the stored values in use', () async {
      final fixture = _Fixture(
        storedValues: const {'language': 'en'},
        writes: WriteBehaviour.fail,
      );

      await fixture.load();

      expect(fixture.language, Language.english);
    });

    test('a failed change keeps the stored value', () async {
      final fixture = _Fixture(
        storedValues: const {'language': 'en'},
        writes: WriteBehaviour.fail,
      );
      await fixture.load();

      await fixture.controller.changeLanguage(language: Language.danish);

      expect(fixture.controller.current.language, Language.english);
    });
  });

  group('settings state', () {
    test('not loaded compares by state', () {
      expect(const SettingsNotLoaded(), const SettingsNotLoaded());
    });

    test('ready compares by state', () {
      expect(
        const SettingsReady(settings: Settings.defaults),
        const SettingsReady(settings: Settings.defaults),
      );
    });

    test('unsaved hashes by state', () {
      expect(
        const SettingsUnsaved(
          settings: Settings.defaults,
          failure: StorageFailure(detail: 'x'),
        ).hashCode,
        const SettingsUnsaved(
          settings: Settings.defaults,
          failure: StorageFailure(detail: 'x'),
        ).hashCode,
      );
    });
  });

  group('radius draft', () {
    test('starts without a draft', () {
      final fixture = _Fixture();

      expect(fixture.draft, const NoDraft());
    });

    test('tracks a drag', () {
      final fixture = _Fixture();

      fixture.draftNotifier.drag(radius: const Km(22));

      expect(fixture.draft, isA<Dragging>());
    });

    test('clears on release', () {
      final fixture = _Fixture();
      fixture.draftNotifier
        ..drag(radius: const Km(22))
        ..release();

      expect(fixture.draft, const NoDraft());
    });
  });
}

final class _Fixture {
  factory _Fixture({
    Map<String, String> storedValues = const {},
    WriteBehaviour writes = WriteBehaviour.succeed,
  }) {
    final harness = TestContainer.build(storedValues: storedValues)
      ..storage.behaviour = writes;
    addTearDown(harness.dispose);
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  SettingsController get controller =>
      _harness.read(settingsControllerProvider.notifier);

  SettingsState get state => _harness.read(settingsControllerProvider);

  Language get language => _harness.read(currentLanguageProvider);

  Settings get current => _harness.read(currentSettingsProvider);

  Map<String, String> get stored => _harness.storage.snapshot;

  RecordingEventBus get events => _harness.events;

  SearchRadiusDraft get draftNotifier =>
      _harness.read(searchRadiusDraftProvider.notifier);

  RadiusDraft get draft => _harness.read(searchRadiusDraftProvider);

  Future<void> load() => controller.load();

  Future<void> changeEverything() async {
    await controller.changeLanguage(language: Language.english);
    await controller.changeFirstDayOfWeek(firstDay: FirstDayOfWeek.sunday);
    await controller.changeCleanTimeUnitOrder(
      order: CleanTimeUnitOrder.daysMonthsYears,
    );
    await controller.changeSearchRadius(radius: const Km(30));
  }
}
