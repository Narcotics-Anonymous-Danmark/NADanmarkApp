@Tags(['unit'])
library;

import 'package:adapter_storage/adapter_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('reading', () {
    test('an empty store reads the defaults', () async {
      final fixture = _Fixture();

      expect(await fixture.store.read(), Settings.defaults);
    });

    test('a malformed radius falls back to the default', () async {
      final fixture = _Fixture();
      await fixture.storeRaw(
        key: const StorageKey('searchRange'),
        value: 'abc',
      );

      final settings = await fixture.store.read();

      expect(settings.searchRadius, const Km(15));
    });

    test('well-formed values survive next to malformed ones', () async {
      final fixture = _Fixture();
      await fixture.storeRaw(
        key: const StorageKey('searchRange'),
        value: 'abc',
      );
      await fixture.storeRaw(key: const StorageKey('language'), value: 'en');

      final settings = await fixture.store.read();

      expect(settings.language, Language.english);
    });
  });

  group('writing', () {
    test('a write succeeds with the written settings', () async {
      final fixture = _Fixture();

      final result = await fixture.store.write(settings: _changed);

      expect(result, const Ok<Settings, StorageFailure>(value: _changed));
    });

    test('a write uses the legacy wire values', () async {
      final fixture = _Fixture();

      await fixture.store.write(settings: _changed);

      expect(
        await fixture.raw(key: const StorageKey('firstday')),
        const StoredString(value: 'su'),
      );
    });

    test('written settings are read back', () async {
      final fixture = _Fixture();

      await fixture.store.write(settings: _changed);

      expect(await fixture.store.read(), _changed);
    });
  });

  group('storageOverrides', () {
    test('binds both storage ports', () {
      final container = _Fixture().overriddenContainer();

      expect(
        container.read(settingsPortProvider),
        isA<KeyValueSettingsStore>(),
      );
      expect(
        container.read(keyValueStorePortProvider),
        isA<SharedPreferencesStore>(),
      );
    });
  });
}

const Settings _changed = Settings(
  language: Language.english,
  firstDayOfWeek: FirstDayOfWeek.sunday,
  cleanTimeUnitOrder: CleanTimeUnitOrder.daysMonthsYears,
  searchRadius: Km(30),
);

final class _Fixture {
  factory _Fixture() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final preferences = SharedPreferencesAsync();
    return _Fixture._(
      preferences: preferences,
      store: KeyValueSettingsStore(
        store: SharedPreferencesStore(preferences: preferences),
      ),
    );
  }

  const _Fixture._({
    required SharedPreferencesAsync preferences,
    required this.store,
  }) : _preferences = preferences;

  final SharedPreferencesAsync _preferences;
  final KeyValueSettingsStore store;

  Future<void> storeRaw({
    required StorageKey key,
    required String value,
  }) => _preferences.setString(key.name, value);

  Future<StoredValue> raw({required StorageKey key}) async =>
      switch (await _preferences.getString(key.name)) {
        final String value => StoredString(value: value),
        null => const NothingStored(),
      };

  ProviderContainer overriddenContainer() {
    final container = ProviderContainer(
      overrides: storageOverrides(preferences: _preferences),
    );
    addTearDown(container.dispose);
    return container;
  }
}
