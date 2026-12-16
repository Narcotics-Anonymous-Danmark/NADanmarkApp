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

import '../support/refusing_shared_preferences_mimic.dart';

void main() {
  group('storageOverrides', () {
    test('binds the key-value port to shared preferences', () async {
      final fixture = _Fixture.seeded(values: const {'firstday': 'mo'});

      final read = await fixture.overriddenPort().read(
        key: const StorageKey('firstday'),
      );

      expect(read, const StoredString(value: 'mo'));
    });
  });

  group('SharedPreferencesStore failures', () {
    test('turns platform exceptions into storage failures', () async {
      final fixture = _Fixture.refusing();

      final outcome = await fixture.store.write(
        key: const StorageKey('language'),
        value: 'da',
      );

      expect(outcome, isA<Err<StorageKey, StorageFailure>>());
    });
  });
}

final class _Fixture {
  factory _Fixture.seeded({required Map<String, String> values}) {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData(values);
    return _Fixture._(preferences: SharedPreferencesAsync());
  }

  factory _Fixture.refusing() {
    SharedPreferencesAsyncPlatform.instance = RefusingSharedPreferencesMimic();
    return _Fixture._(preferences: SharedPreferencesAsync());
  }

  const _Fixture._({required SharedPreferencesAsync preferences})
    : _preferences = preferences;

  final SharedPreferencesAsync _preferences;

  SharedPreferencesStore get store =>
      SharedPreferencesStore(preferences: _preferences);

  KeyValueStorePort overriddenPort() {
    final container = ProviderContainer(
      overrides: storageOverrides(preferences: _preferences),
    );
    addTearDown(container.dispose);
    return container.read(keyValueStorePortProvider);
  }
}
