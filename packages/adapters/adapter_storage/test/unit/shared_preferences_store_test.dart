@Tags(['unit'])
library;

import 'package:adapter_storage/adapter_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('reading', () {
    test('reads a stored string', () async {
      final fixture = _Fixture(seeded: const {'language': 'en'});

      final read = await fixture.store.read(key: const StorageKey('language'));

      expect(read, const StoredString(value: 'en'));
    });

    test('reports nothing stored for an unknown key', () async {
      final fixture = _Fixture();

      final read = await fixture.store.read(key: const StorageKey('missing'));

      expect(read, const NothingStored());
    });
  });

  group('listing', () {
    test('lists the written keys by prefix', () async {
      final fixture = _Fixture();

      await fixture.writeResumeAndOther();

      expect(
        await fixture.store.keysWithPrefix(prefix: 'mediaResume.'),
        [const StorageKey('mediaResume.book.a')],
      );
    });
  });

  group('removing', () {
    test('a removal succeeds with the removed key', () async {
      final fixture = _Fixture();
      await fixture.writeResumeAndOther();

      final removed = await fixture.store.remove(key: _other);

      expect(removed, const Ok<StorageKey, StorageFailure>(value: _other));
    });

    test('a removed key reads as nothing stored', () async {
      final fixture = _Fixture();
      await fixture.writeResumeAndOther();

      await fixture.store.remove(key: _other);

      expect(await fixture.store.read(key: _other), const NothingStored());
    });
  });
}

const StorageKey _other = StorageKey('other');

final class _Fixture {
  factory _Fixture({Map<String, String> seeded = const {}}) {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData(seeded);
    return _Fixture._(
      store: SharedPreferencesStore(preferences: SharedPreferencesAsync()),
    );
  }

  const _Fixture._({required this.store});

  final SharedPreferencesStore store;

  Future<void> writeResumeAndOther() async {
    await store.write(key: const StorageKey('mediaResume.book.a'), value: '1');
    await store.write(key: _other, value: '2');
  }
}
