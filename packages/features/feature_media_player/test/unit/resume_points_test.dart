@Tags(['unit'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('loading', () {
    test('the library is loading at first', () {
      final fixture = _Fixture.withBookPoint();

      expect(fixture.library, isA<Loading<ResumeLibrary>>());
    });

    test('the library loads both indexes from storage', () async {
      final fixture = _Fixture.withBookPoint();

      await fixture.load();

      expect(
        fixture.library,
        Loaded(
          value: ResumeLibrary.empty.withIndex(
            kind: PlaylistKind.book,
            index: ResumeIndex.empty.withPoint(
              id: _howAndWhy,
              point: aResumePoint(),
            ),
          ),
        ),
      );
    });

    test('an unreadable index reads as empty', () async {
      final fixture = _Fixture.withUnreadableIndex();

      await fixture.load();

      expect(fixture.library, const Loaded(value: ResumeLibrary.empty));
    });
  });

  group('clearing', () {
    test('removes the stored point', () async {
      final fixture = _Fixture.withBookPoint();

      await fixture.clear(kind: PlaylistKind.book, id: _howAndWhy);

      expect(
        fixture.storedKeys,
        isNot(contains('mediaResume.book.how-and-why')),
      );
    });

    test('removes the point from the index', () async {
      final fixture = _Fixture.withBookPoint();

      await fixture.clear(kind: PlaylistKind.book, id: _howAndWhy);

      expect(fixture.bookIndex.points.keys, isNot(contains(_howAndWhy)));
    });

    test('empties the library', () async {
      final fixture = _Fixture.withBookPoint();

      await fixture.clear(kind: PlaylistKind.book, id: _howAndWhy);

      expect(fixture.library, const Loaded(value: ResumeLibrary.empty));
    });

    test('a point that is not indexed leaves the index alone', () async {
      final fixture = _Fixture.empty();

      await fixture.clear(kind: PlaylistKind.speak, id: aSpeakUrl);

      expect(fixture.writes, isEmpty);
    });

    test('a point that is not indexed is still removed', () async {
      final fixture = _Fixture.empty();

      await fixture.clear(kind: PlaylistKind.speak, id: aSpeakUrl);

      expect(
        fixture.removals.single.name,
        'mediaResume.speak.${aSpeakUrl.value}',
      );
    });
  });

  group('saving', () {
    test('updates the point', () async {
      final fixture = _Fixture.empty();

      await fixture.saveSpeak();

      expect(
        await fixture.pointFor(kind: PlaylistKind.speak, id: aSpeakUrl),
        ResumeAt(point: aResumePoint(trackIndex: const TrackIndex(0))),
      );
    });

    test('updates the index and the library', () async {
      final fixture = _Fixture.empty();

      await fixture.saveSpeak();

      expect(
        fixture.library,
        isA<Loaded<ResumeLibrary>>().having(
          (loaded) => loaded.value.speaks.stateOf(id: aSpeakUrl),
          'speak',
          ResumeAt(point: aResumePoint(trackIndex: const TrackIndex(0))),
        ),
      );
    });

    test('leaves other playlists not started', () async {
      final fixture = _Fixture.empty();

      await fixture.saveSpeak();

      expect(
        await fixture.pointFor(kind: PlaylistKind.book, id: _howAndWhy),
        const NotStarted(),
      );
    });
  });

  group('ResumeLibrary', () {
    test('libraries compare by value', () {
      expect(ResumeLibrary.empty, ResumeLibrary.empty);
      expect(ResumeLibrary.empty.hashCode, ResumeLibrary.empty.hashCode);
    });

    test('an empty library has empty indexes', () {
      expect(
        ResumeLibrary.empty.of(kind: PlaylistKind.speak),
        ResumeIndex.empty,
      );
    });

    test('a library prints its name', () {
      expect(ResumeLibrary.empty.toString(), contains('ResumeLibrary'));
    });
  });
}

const PlaylistId _howAndWhy = PlaylistId('how-and-why');

final class _Fixture {
  factory _Fixture.empty() => _Fixture._(harness: playerHarness());

  factory _Fixture.withBookPoint() => _Fixture._(
    harness: playerHarness(
      storedValues: aStoredResumePoint(point: aResumePoint(), id: _howAndWhy),
    ),
  );

  factory _Fixture.withUnreadableIndex() => _Fixture._(
    harness: playerHarness(
      storedValues: const {'mediaResume.index.book': 'oops'},
    ),
  );

  const _Fixture._({required PlayerHarness harness}) : _harness = harness;

  final PlayerHarness _harness;

  ResumePoints get _points =>
      _harness.container.read(resumePointsProvider.notifier);

  LoadResult<ResumeLibrary> get library =>
      _harness.container.read(resumePointsProvider);

  Iterable<String> get storedKeys => _harness.storage.snapshot.keys;

  ResumeIndex get bookIndex => _harness.index();

  List<StorageKey> get writes => _harness.storage.writes;

  List<StorageKey> get removals => _harness.storage.removals;

  Future<void> load() async {
    _harness.container.read(resumePointsProvider);
    await flush();
  }

  Future<void> clear({required PlaylistKind kind, required PlaylistId id}) =>
      _points.clear(kind: kind, id: id);

  Future<void> saveSpeak() => _points.save(
    kind: PlaylistKind.speak,
    id: aSpeakUrl,
    point: aResumePoint(trackIndex: const TrackIndex(0)),
  );

  Future<ResumeState> pointFor({
    required PlaylistKind kind,
    required PlaylistId id,
  }) => _points.pointFor(kind: kind, id: id);
}
