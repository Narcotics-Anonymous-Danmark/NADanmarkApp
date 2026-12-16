@Tags(['unit'])
library;

import 'package:feature_audiobooks/feature_audiobooks.dart';
import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_l10n/na_l10n.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('books', () {
    test('covers follow the book', () {
      expect(
        AudiobookId.howAndWhy.cover,
        const AssetKey(
          'packages/feature_audiobooks/assets/covers/how-and-why.png',
        ),
      );
    });

    test('every cover is bundled and used for the playlist', () async {
      final bundle = RepoAssetBundle.locate();

      for (final id in AudiobookId.values) {
        final bytes = await bundle.load(id.cover.path);

        expect(bytes.lengthInBytes, greaterThan(0));
        expect(id.playlistCover, BundledCover(asset: id.cover));
      }
    });

    test('titles follow the book', () {
      final l10n = lookupAppLocalizations(Language.danish.locale);

      expect(AudiobookId.values.map((id) => id.title(l10n: l10n)), [
        'Basis Tekst',
        'Det Virker: Hvordan og Hvorfor',
        'Vejledninger i Trinarbejde',
      ]);
    });
  });

  group('live listening', () {
    test('is this book while it plays', () {
      expect(
        listeningTo(book: AudiobookId.basicText, player: _playing()),
        isA<ListeningLive>(),
      );
    });

    test('is not another book', () {
      expect(
        listeningTo(
          book: AudiobookId.basicText,
          player: _playing(id: AudiobookId.howAndWhy),
        ),
        isA<NotListening>(),
      );
    });

    test('is nothing while the player is idle', () {
      expect(
        listeningTo(book: AudiobookId.basicText, player: const PlayerIdle()),
        isA<NotListening>(),
      );
    });
  });

  group('book progress', () {
    test('reads the library once the book is loaded', () {
      expect(
        bookProgressOf(
          book: AudiobookId.basicText,
          loaded: Loaded(value: _book),
          library: _savedBasicText(),
          player: const PlayerIdle(),
        ),
        isA<SavedBookProgress>(),
      );
    });

    test('needs the book', () {
      expect(
        bookProgressOf(
          book: AudiobookId.basicText,
          loaded: const Loading(),
          library: _savedBasicText(),
          player: const PlayerIdle(),
        ),
        const NoBookProgress(),
      );
    });

    test('is not started while the library loads', () {
      expect(
        savedFor(book: AudiobookId.basicText, library: const Loading()),
        const NotStarted(),
      );
    });
  });

  group('continue chapter', () {
    test('is the playing one', () {
      expect(
        continueChapterOf(
          book: _book,
          saved: const NotStarted(),
          player: _playing(),
        ),
        const ContinueAt(index: TrackIndex(2)),
      );
    });

    test('is a valid saved one when idle', () {
      expect(
        continueChapterOf(
          book: _book,
          saved: ResumeAt(point: aResumePoint(trackIndex: const TrackIndex(3))),
          player: const PlayerIdle(),
        ),
        const ContinueAt(index: TrackIndex(3)),
      );
    });

    test('is nothing for a saved chapter the book lacks', () {
      expect(
        continueChapterOf(
          book: _book,
          saved: ResumeAt(point: aResumePoint(trackIndex: const TrackIndex(9))),
          player: const PlayerIdle(),
        ),
        const NothingToContinue(),
      );
    });
  });

  group('chapter states', () {
    test('a playing chapter shows pause', () {
      expect(
        chapterStateOf(
          book: _book,
          index: const TrackIndex(2),
          saved: const NotStarted(),
          player: _playing(),
        ).icon,
        ChapterIcon.pause,
      );
    });

    test('a paused chapter shows live progress and play', () {
      expect(
        chapterStateOf(
          book: _book,
          index: const TrackIndex(2),
          saved: const NotStarted(),
          player: _playing(status: ActiveStatus.paused),
        ),
        ChapterState(
          progress: TrackProgress.live(
            position: 30.seconds,
            length: KnownLength(duration: 490.seconds),
          ),
          icon: ChapterIcon.play,
        ),
      );
    });

    test('a saved chapter shows saved progress', () {
      expect(
        chapterStateOf(
          book: _book,
          index: const TrackIndex(4),
          saved: ResumeAt(point: aResumePoint()),
          player: const PlayerIdle(),
        ).progress,
        isA<ResumeProgress>(),
      );
    });

    test('another chapter shows no progress', () {
      expect(
        chapterStateOf(
          book: _book,
          index: const TrackIndex(1),
          saved: ResumeAt(point: aResumePoint()),
          player: _playing(),
        ).progress,
        const NoProgress(),
      );
    });
  });

  group('the loader', () {
    test('starts loading', () {
      final fixture = _Fixture();

      expect(
        fixture.bookOf(id: AudiobookId.basicText),
        isA<Loading<Audiobook>>(),
      );
    });

    test('holds the book', () async {
      final fixture = _Fixture();

      await fixture.load(id: AudiobookId.basicText);

      expect(
        fixture.bookOf(id: AudiobookId.basicText),
        Loaded(value: anAudiobook()),
      );
    });

    test('holds the failure', () async {
      final fixture = _Fixture();

      await fixture.load(id: AudiobookId.howAndWhy);

      expect(
        fixture.bookOf(id: AudiobookId.howAndWhy),
        isA<Failed<Audiobook>>(),
      );
    });
  });
}

final Audiobook _book = anAudiobook();

PlayerActive _playing({
  AudiobookId id = AudiobookId.basicText,
  ActiveStatus status = ActiveStatus.playing,
}) => PlayerActive(
  playlist: anAudiobook(id: id).playlist(cover: const NoCover()),
  trackIndex: const TrackIndex(2),
  status: status,
  position: 30.seconds,
  length: KnownLength(duration: 490.seconds),
);

LoadResult<ResumeLibrary> _savedBasicText() => Loaded(
  value: ResumeLibrary.empty.withIndex(
    kind: PlaylistKind.book,
    index: ResumeIndex.empty.withPoint(
      id: AudiobookId.basicText.playlistId,
      point: aResumePoint(),
    ),
  ),
);

final class _Fixture {
  factory _Fixture() {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.audiobooks.serve(
      book: AudiobookId.howAndWhy,
      outcome: const Err(error: UnavailableFailure(what: 'x')),
    );
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  LoadResult<Audiobook> bookOf({required AudiobookId id}) =>
      _harness.read(audiobookProvider(id));

  Future<void> load({required AudiobookId id}) async {
    _harness.read(audiobookProvider(id));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }
}
