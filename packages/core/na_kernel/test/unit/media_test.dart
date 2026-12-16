@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/media.dart';

void main() {
  group('duration labels', () {
    test('minutes and seconds parse', () {
      expect(const DurationLabel('8:10').length, lengthOf(490.seconds));
    });

    test('hours, minutes and seconds parse', () {
      expect(const DurationLabel('1:02:03').length, lengthOf(3723.seconds));
    });

    test('long books parse', () {
      expect(const DurationLabel('13:53:58').length, lengthOf(50038.seconds));
    });

    test('malformed labels are an unknown length', () {
      for (final label in const [
        DurationLabel('abc'),
        DurationLabel(''),
        DurationLabel('1:2:3:4'),
        DurationLabel('0:00'),
      ]) {
        expect(label.length, const UnknownLength());
      }
    });
  });

  group('Playlist model', () {
    test('tracks are found by index', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(
        book.trackAt(index: const TrackIndex(2)),
        isA<FoundTrack>().having(
          (found) => found.track,
          'track',
          book.tracks[2],
        ),
      );
    });

    test('an index outside the playlist finds no track', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(book.trackAt(index: const TrackIndex(3)), isA<NoTrackAt>());
      expect(book.trackAt(index: const TrackIndex(-1)), isA<NoTrackAt>());
    });

    test('tracks are found by id', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(
        book.trackWithId(id: book.tracks[1].id),
        isA<FoundTrack>().having(
          (found) => found.index,
          'index',
          const TrackIndex(1),
        ),
      );
    });

    test('an unknown id finds no track', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(
        book.trackWithId(id: const TrackId('gone')),
        isA<NoTrackAt>(),
      );
    });

    test('the first track has no previous', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(
        book.previousOf(index: const TrackIndex(0)),
        Neighbour.unavailable,
      );
    });

    test('a middle track has a previous and a next', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(book.previousOf(index: const TrackIndex(1)), Neighbour.available);
      expect(book.nextOf(index: const TrackIndex(1)), Neighbour.available);
    });

    test('the last track has no next', () {
      final book = aBook(chapters: const ChapterCount(3));

      expect(book.nextOf(index: const TrackIndex(2)), Neighbour.unavailable);
    });

    test('playlists compare by value', () {
      expect(aBook(), aBook());
      expect(aBook().hashCode, aBook().hashCode);
    });

    test('playlists with other chapters differ', () {
      expect(aBook(), isNot(aBook(chapters: const ChapterCount(2))));
    });

    test('playlists describe their kind and id', () {
      expect(aBook().toString(), 'MediaPlaylist(book basic-text)');
    });
  });

  group('lengths', () {
    test('keep whole seconds', () {
      expect(
        MediaLength.of(duration: const Duration(milliseconds: 490900)),
        lengthOf(490.seconds),
      );
    });

    test('treat zero as unknown', () {
      expect(MediaLength.of(duration: Duration.zero), const UnknownLength());
    });

    test('an unknown length is zero', () {
      expect(const UnknownLength().orZero, Duration.zero);
    });
  });

  group('Play semantics', () {
    test('continue a book', () {
      expect(
        _start(resume: ResumeAt(point: aPoint())),
        TrackStart(index: const TrackIndex(4), position: 120.seconds),
      );
    });

    test('explicit other chapter starts at zero', () {
      expect(
        _start(
          resume: ResumeAt(point: aPoint()),
          request: const StartTrack(index: TrackIndex(6)),
        ),
        const TrackStart(index: TrackIndex(6), position: Duration.zero),
      );
    });

    test('explicit resume chapter keeps the position', () {
      expect(
        _start(
          resume: ResumeAt(point: aPoint()),
          request: const StartTrack(index: TrackIndex(4)),
        ),
        TrackStart(index: const TrackIndex(4), position: 120.seconds),
      );
    });

    test('tiny resume position is dropped', () {
      expect(
        _start(
          resume: ResumeAt(point: aPoint(position: 2.seconds)),
        ),
        const TrackStart(index: TrackIndex(4), position: Duration.zero),
      );
    });

    test('stale resume track is found by id', () {
      expect(
        _start(
          resume: ResumeAt(
            point: aPoint(
              trackIndex: const TrackIndex(3),
              trackId: chapterId(const TrackIndex(5)),
            ),
          ),
        ),
        TrackStart(index: const TrackIndex(5), position: 120.seconds),
      );
    });

    test('a resume track that no longer exists starts the playlist', () {
      expect(
        _start(
          resume: ResumeAt(
            point: aPoint(
              trackIndex: const TrackIndex(3),
              trackId: const TrackId('https://gone.dk/x.mp3'),
            ),
          ),
        ),
        const TrackStart(index: TrackIndex(0), position: Duration.zero),
      );
    });

    test('no resume point starts at the first track', () {
      expect(
        _start(resume: const NotStarted()),
        const TrackStart(index: TrackIndex(0), position: Duration.zero),
      );
    });
  });

  group('Player state', () {
    test('seek is clamped below the length', () {
      expect(
        _active(length: lengthOf(300.seconds)).clampSeek(target: 400.seconds),
        299.seconds,
      );
    });

    test('seek is clamped at zero', () {
      expect(_active().clampSeek(target: (-5).seconds), Duration.zero);
    });

    test('seek is not clamped without a length', () {
      expect(_active().clampSeek(target: 400.seconds), 400.seconds);
    });

    test('a status copy changes the status', () {
      expect(
        _active().withStatus(status: ActiveStatus.paused).status,
        ActiveStatus.paused,
      );
    });

    test('a position copy changes the position', () {
      expect(_active().withPosition(position: 5.seconds).position, 5.seconds);
    });

    test('a length copy changes the length', () {
      expect(
        _active().withLength(length: lengthOf(9.seconds)).length,
        lengthOf(9.seconds),
      );
    });

    test('the active track is the one at the track index', () {
      expect(_active().track, aBook().tracks[1]);
    });

    test('active states compare by value', () {
      expect(_active(), _active());
      expect(_active().hashCode, _active().hashCode);
    });

    test('idle states compare by value', () {
      expect(const PlayerIdle(), const PlayerIdle());
    });

    test('active states describe themselves', () {
      expect(_active().toString(), contains('basic-text #1 playing 100 s'));
    });
  });

  group('Progress labels shared by lists', () {
    test('continue label', () {
      expect(
        TrackProgress.ofResume(
          resume: ResumeAt(point: aPoint(position: 65.seconds)),
          label: const UnknownLength(),
        ),
        ResumeProgress(
          position: 65.seconds,
          fraction: const KnownFraction(value: 65 / 600),
          remaining: lengthOf(535.seconds),
        ),
      );
    });

    test('the label duration is used when the point has none', () {
      expect(
        TrackProgress.ofResume(
          resume: ResumeAt(
            point: aPoint(position: 95.seconds, length: const UnknownLength()),
          ),
          label: lengthOf(490.seconds),
        ),
        ResumeProgress(
          position: 95.seconds,
          fraction: const KnownFraction(value: 95 / 490),
          remaining: lengthOf(395.seconds),
        ),
      );
    });

    test('no length at all keeps the position only', () {
      expect(
        TrackProgress.ofResume(
          resume: ResumeAt(
            point: aPoint(position: 95.seconds, length: const UnknownLength()),
          ),
          label: const UnknownLength(),
        ),
        ResumeProgress(
          position: 95.seconds,
          fraction: const UnknownFraction(),
          remaining: const UnknownLength(),
        ),
      );
    });

    test('below five seconds shows nothing', () {
      expect(
        TrackProgress.ofResume(
          resume: ResumeAt(point: aPoint(position: 4.seconds)),
          label: const UnknownLength(),
        ),
        const NoProgress(),
      );
    });

    test('almost finished shows nothing', () {
      expect(
        TrackProgress.ofResume(
          resume: ResumeAt(point: aPoint(position: 598.seconds)),
          label: const UnknownLength(),
        ),
        const NoProgress(),
      );
    });

    test('not started shows nothing', () {
      expect(
        TrackProgress.ofResume(
          resume: const NotStarted(),
          label: const UnknownLength(),
        ),
        const NoProgress(),
      );
    });

    test('live progress with a length', () {
      expect(
        TrackProgress.live(position: 30.seconds, length: lengthOf(120.seconds)),
        LiveProgress(
          position: 30.seconds,
          length: lengthOf(120.seconds),
          fraction: const KnownFraction(value: 0.25),
        ),
      );
    });

    test('live progress without a length', () {
      expect(
        TrackProgress.live(position: 30.seconds, length: const UnknownLength()),
        LiveProgress(
          position: 30.seconds,
          length: const UnknownLength(),
          fraction: const KnownFraction(value: 0),
        ),
      );
    });
  });

  group('Book progress', () {
    test('saved progress label', () {
      expect(
        BookProgress.of(
          chapters: _chapters(),
          saved: ResumeAt(point: aPoint()),
          listening: const NotListening(),
        ),
        SavedBookProgress(
          chapter: const TrackIndex(4),
          count: const ChapterCount(6),
          fraction: const KnownFraction(value: 1920 / 3000),
          remaining: lengthOf((3000 - 1920).seconds),
        ),
      );
    });

    test('a book barely started has no progress', () {
      expect(
        BookProgress.of(
          chapters: _chapters(),
          saved: ResumeAt(
            point: aPoint(trackIndex: const TrackIndex(0), position: 2.seconds),
          ),
          listening: const NotListening(),
        ),
        const NoBookProgress(),
      );
    });

    test('a book not started has no progress', () {
      expect(
        BookProgress.of(
          chapters: _chapters(),
          saved: const NotStarted(),
          listening: const NotListening(),
        ),
        const NoBookProgress(),
      );
    });

    test('live progress while playing', () {
      expect(
        BookProgress.of(
          chapters: _chapters(),
          saved: const NotStarted(),
          listening: ListeningLive(
            chapter: const TrackIndex(2),
            position: 0.seconds,
          ),
        ),
        const LiveBookProgress(
          chapter: TrackIndex(2),
          count: ChapterCount(6),
          fraction: KnownFraction(value: 800 / 3000),
        ),
      );
    });

    test('a chapter out of range shows nothing', () {
      expect(
        BookProgress.of(
          chapters: _chapters(),
          saved: ResumeAt(point: aPoint(trackIndex: const TrackIndex(6))),
          listening: const NotListening(),
        ),
        const NoBookProgress(),
      );
    });

    test('an empty book shows nothing', () {
      expect(
        BookProgress.of(
          chapters: const [],
          saved: ResumeAt(point: aPoint()),
          listening: const NotListening(),
        ),
        const NoBookProgress(),
      );
    });

    test('elapsed time is capped at the total', () {
      expect(
        BookProgress.of(
          chapters: _chapters(),
          saved: ResumeAt(
            point: aPoint(
              trackIndex: const TrackIndex(5),
              position: 900.seconds,
            ),
          ),
          listening: const NotListening(),
        ),
        const SavedBookProgress(
          chapter: TrackIndex(5),
          count: ChapterCount(6),
          fraction: KnownFraction(value: 1),
          remaining: UnknownLength(),
        ),
      );
    });
  });

  group('Resume points', () {
    test('positions are floored to whole seconds', () {
      final point = ResumePoint(
        trackId: const TrackId('t'),
        trackIndex: const TrackIndex(0),
        position: const Duration(milliseconds: 12999),
        length: const UnknownLength(),
        updatedAt: Instant(DateTime.utc(2026)),
      );

      expect(point.position, 12.seconds);
    });

    test('book keys follow the legacy scheme', () {
      expect(
        PlaylistKind.book.pointKey(id: const PlaylistId('basic-text')),
        const StorageKey('mediaResume.book.basic-text'),
      );
    });

    test('speak keys follow the legacy scheme', () {
      expect(
        PlaylistKind.speak.pointKey(id: const PlaylistId('https://x.dk/a.mp3')),
        const StorageKey('mediaResume.speak.https://x.dk/a.mp3'),
      );
    });

    test('index keys follow the legacy scheme', () {
      expect(
        PlaylistKind.speak.indexKey,
        const StorageKey('mediaResume.index.speak'),
      );
    });
  });

  group('the resume index', () {
    test('adds points', () {
      final index = _indexWithPoint();

      expect(index.stateOf(id: _howAndWhy), ResumeAt(point: aPoint()));
    });

    test('removes points', () {
      final index = _indexWithPoint();

      final removed = index.without(id: _howAndWhy);

      expect(removed.stateOf(id: _howAndWhy), const NotStarted());
    });

    test('replaces points', () {
      final index = _indexWithPoint();

      final replaced = index.withPoint(
        id: _howAndWhy,
        point: aPoint(position: 9.seconds),
      );

      expect(replaced.points[_howAndWhy], aPoint(position: 9.seconds));
    });

    test('compares by value', () {
      expect(_indexWithPoint(), _indexWithPoint());
      expect(_indexWithPoint().hashCode, _indexWithPoint().hashCode);
    });
  });
}

const PlaylistId _howAndWhy = PlaylistId('how-and-why');

ResumeIndex _indexWithPoint() =>
    ResumeIndex.empty.withPoint(id: _howAndWhy, point: aPoint());

TrackStart _start({
  required ResumeState resume,
  StartRequest request = const ContinueListening(),
}) => TrackStart.resolve(playlist: aBook(), resume: resume, request: request);

PlayerActive _active({MediaLength length = const UnknownLength()}) =>
    PlayerActive(
      playlist: aBook(),
      trackIndex: const TrackIndex(1),
      status: ActiveStatus.playing,
      position: 100.seconds,
      length: length,
    );

List<MediaLength> _chapters() => [
  lengthOf(400.seconds),
  lengthOf(400.seconds),
  lengthOf(500.seconds),
  lengthOf(500.seconds),
  lengthOf(600.seconds),
  lengthOf(600.seconds),
];
