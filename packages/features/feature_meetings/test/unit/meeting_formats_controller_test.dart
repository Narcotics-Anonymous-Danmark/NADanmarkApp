@Tags(['unit'])
library;

import 'package:feature_meetings/feature_meetings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('cache', () {
    test('a fresh cache is used without the network', () async {
      final fixture = _Fixture(cache: _Cache.fresh);

      await fixture.ensureLoaded();

      expect(fixture.loadedRows, [aMeetingFormatRow()]);
      expect(fixture.fetches, 0);
    });

    test('without a cache the rows are fetched', () async {
      final fixture = _Fixture();

      await fixture.ensureLoaded();

      expect(fixture.loadedRows, hasLength(54));
      expect(fixture.fetches, 1);
    });

    test('without a cache the fetched rows are cached', () async {
      final fixture = _Fixture();

      await fixture.ensureLoaded();

      expect(fixture.cachedFetchedAt, anInstant());
    });

    test('a stale cache is refreshed and used when the fetch fails', () async {
      final fixture = _Fixture(cache: _Cache.stale, fetch: _Fetch.fails);

      await fixture.ensureLoaded();

      expect(fixture.loadedRows, [aMeetingFormatRow()]);
      expect(fixture.fetches, 1);
      expect(fixture.writes, isEmpty);
    });
  });

  group('failures', () {
    test('a failure without cache leaves no rows', () async {
      final fixture = _Fixture(fetch: _Fetch.fails);

      await fixture.ensureLoaded();

      expect(fixture.loadedRows, isEmpty);
    });

    test('a failure is not retried within sixty seconds', () async {
      final fixture = _Fixture(fetch: _Fetch.fails);
      await fixture.ensureLoaded();

      fixture.advance(by: const Duration(seconds: 59));
      await fixture.ensureLoaded();

      expect(fixture.fetches, 1);
    });

    test('a failure is retried after sixty seconds', () async {
      final fixture = _Fixture(fetch: _Fetch.fails);
      await fixture.ensureLoaded();
      fixture.advance(by: const Duration(seconds: 59));
      await fixture.ensureLoaded();

      fixture
        ..advance(by: const Duration(seconds: 1))
        ..serveRecordedRows();
      await fixture.ensureLoaded();

      expect(fixture.fetches, 2);
      expect(fixture.loadedRows, hasLength(54));
    });

    test('an empty answer is never cached', () async {
      final fixture = _Fixture(fetch: _Fetch.answersEmpty);

      await fixture.ensureLoaded();
      await fixture.ensureLoaded();

      expect(fixture.writes, isEmpty);
    });

    test('an empty answer counts as a failure', () async {
      final fixture = _Fixture(fetch: _Fetch.answersEmpty);

      await fixture.ensureLoaded();
      await fixture.ensureLoaded();

      expect(fixture.fetches, 1);
    });
  });

  group('fetching', () {
    test('concurrent requests share one fetch', () async {
      final fixture = _Fixture();
      final gate = fixture.holdFetch();
      final waiting = List.generate(20, (index) => fixture.ensureLoaded());

      await Future<void>.delayed(Duration.zero);
      gate.open();
      await Future.wait(waiting);

      expect(fixture.fetches, 1);
    });

    test('fetched rows stay fresh for almost seven days', () async {
      final fixture = _Fixture();
      await fixture.ensureLoaded();

      fixture.advance(by: const Duration(days: 6, hours: 23));
      await fixture.ensureLoaded();

      expect(fixture.fetches, 1);
    });

    test('fetched rows are fetched again after seven days', () async {
      final fixture = _Fixture();
      await fixture.ensureLoaded();
      fixture.advance(by: const Duration(days: 6, hours: 23));
      await fixture.ensureLoaded();

      fixture.advance(by: const Duration(hours: 1));
      await fixture.ensureLoaded();

      expect(fixture.fetches, 2);
    });
  });

  group('format index', () {
    test('waits for rows', () {
      final fixture = _Fixture();

      expect(
        fixture.index(language: Language.english),
        isA<Loading<FormatIndex>>(),
      );
    });

    test('follows English', () async {
      final fixture = _Fixture();

      await fixture.ensureLoaded();

      expect(
        fixture.nameOfOpen(language: Language.english),
        const FormatName('Open'),
      );
    });

    test('follows Danish', () async {
      final fixture = _Fixture();

      await fixture.ensureLoaded();

      expect(
        fixture.nameOfOpen(language: Language.danish),
        const FormatName('Åben Møde'),
      );
    });
  });
}

enum _Cache { none, fresh, stale }

enum _Fetch { succeeds, fails, answersEmpty }

final class _Fixture {
  factory _Fixture({
    _Cache cache = _Cache.none,
    _Fetch fetch = _Fetch.succeeds,
  }) {
    final harness = TestContainer.build(
      storedValues: switch (cache) {
        _Cache.none => const {},
        _Cache.fresh => _cacheWrittenAt(fetchedAt: anInstant(day: 7)),
        _Cache.stale => _cacheWrittenAt(fetchedAt: anInstant(day: 2)),
      },
    );
    addTearDown(harness.dispose);
    switch (fetch) {
      case _Fetch.succeeds:
        break;
      case _Fetch.fails:
        harness.meetingFormats.rows = const Err(
          error: NetworkFailure(detail: 'offline'),
        );
      case _Fetch.answersEmpty:
        harness.meetingFormats.rows = const Ok(value: []);
    }
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  static const MeetingFormatCodes _openCodes = MeetingFormatCodes(
    keys: [FormatKey('ÅM')],
    sharedIds: [FormatId(17)],
  );

  final TestContainer _harness;

  int get fetches => _harness.meetingFormats.calls;

  List<StorageKey> get writes => _harness.storage.writes;

  List<FormatRow> get loadedRows =>
      switch (_harness.read(meetingFormatsProvider)) {
        Loaded(:final value) => value,
        Loading() || Failed() => fail('formats are not loaded'),
      };

  Instant get cachedFetchedAt => switch (const FormatsCacheCodec().decode(
    text: _harness.storage.snapshot[MeetingFormatKeys.cache.name] ?? '',
  )) {
    Ok(:final value) => value.fetchedAt,
    Err(:final error) => fail('cache not decoded: $error'),
  };

  LoadResult<FormatIndex> index({required Language language}) =>
      _harness.read(formatIndexProvider(language));

  FormatName nameOfOpen({required Language language}) =>
      switch (index(language: language)) {
        Loaded(:final value) =>
          value
              .formatsOf(codes: _openCodes, origin: MeetingOrigin.denmark)
              .single
              .name,
        Loading() || Failed() => fail('index not loaded'),
      };

  Future<void> ensureLoaded() =>
      _harness.read(meetingFormatsProvider.notifier).ensureLoaded();

  PortGate holdFetch() => _harness.meetingFormats.hold();

  void advance({required Duration by}) => _harness.time.advance(by: by);

  void serveRecordedRows() =>
      _harness.meetingFormats.rows = Ok(value: recordedFormatRows());

  static Map<String, String> _cacheWrittenAt({required Instant fetchedAt}) => {
    MeetingFormatKeys.cache.name: const FormatsCacheCodec().encode(
      snapshot: FormatsSnapshot(
        fetchedAt: fetchedAt,
        rows: [aMeetingFormatRow()],
      ),
    ),
  };
}
