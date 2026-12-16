@Tags(['unit'])
library;

import 'package:feature_cleantime/feature_cleantime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('loading', () {
    test('nothing stored means no profiles', () async {
      final fixture = _Fixture();

      expect(await fixture.load(), isA<NoProfiles>());
    });

    test('an unreadable value means no profiles', () async {
      final fixture = _Fixture(
        storedValues: const {'cleantimeProfiles': '"oops"'},
      );

      expect(await fixture.load(), isA<NoProfiles>());
    });

    test('profiles load with a clamped active index', () async {
      final fixture = _Fixture(
        storedValues: aStoredCleantimeProfiles(
          entries: [
            aCleantimeProfile(),
            aCleantimeProfile(name: bo),
          ],
          active: const ProfileIndex(7),
        ),
      );

      final found = await fixture.loadFound();

      expect(found.active, const ProfileIndex(1));
      expect(found.entries, hasLength(2));
    });

    test('an unreadable active index selects the first', () async {
      final fixture = _Fixture(
        storedValues: {
          ...aStoredCleantimeProfiles(),
          'activeCleantimeProfile': 'x',
        },
      );

      final found = await fixture.loadFound();

      expect(found.active, const ProfileIndex(0));
    });

    test('a missing active index selects the first', () async {
      final fixture = _Fixture(
        storedValues: {
          'cleantimeProfiles':
              aStoredCleantimeProfiles()['cleantimeProfiles'] ?? '',
        },
      );

      final found = await fixture.loadFound();

      expect(found.active, const ProfileIndex(0));
    });
  });

  group('saving', () {
    test('saving writes the index', () async {
      final fixture = _Fixture();

      await fixture.save(profiles: _annaAndBoWithBoActive);

      expect(fixture.stored['activeCleantimeProfile'], '1');
    });

    test('saving writes the list', () async {
      final fixture = _Fixture();

      await fixture.save(profiles: _annaAndBoWithBoActive);

      expect(
        fixture.stored['cleantimeProfiles'],
        '[{"name":"Anna","cleanDate":"2020-05-03"},'
        '{"name":"Bo","cleanDate":"2020-05-03"}]',
      );
    });

    test('a failed list write skips the index', () async {
      final fixture = _Fixture(writes: WriteBehaviour.fail);

      final outcome = await fixture.save(profiles: aCleantimeProfiles());

      expect(outcome, isA<Err<StorageKey, StorageFailure>>());
      expect(fixture.stored.containsKey('activeCleantimeProfile'), isFalse);
    });
  });
}

final CleantimeProfiles _annaAndBoWithBoActive = aCleantimeProfiles(
  entries: [
    aCleantimeProfile(),
    aCleantimeProfile(name: bo),
  ],
  active: const ProfileIndex(1),
);

final class _Fixture {
  factory _Fixture({
    Map<String, String> storedValues = const {},
    WriteBehaviour writes = WriteBehaviour.succeed,
  }) {
    final harness = cleantimeHarness(storedValues: storedValues);
    harness.storage.behaviour = writes;
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  CleantimeProfilesStore get _store =>
      _harness.read(cleantimeProfilesStoreProvider);

  Map<String, String> get stored => _harness.storage.snapshot;

  Future<StoredProfiles> load() => _store.load();

  Future<ProfilesFound> loadFound() async => switch (await load()) {
    final ProfilesFound found => found,
    NoProfiles() => throw StateError('no profiles were found'),
  };

  Future<Outcome<StorageKey, StorageFailure>> save({
    required CleantimeProfiles profiles,
  }) => _store.save(profiles: profiles);
}
