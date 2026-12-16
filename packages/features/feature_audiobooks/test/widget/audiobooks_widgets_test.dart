@Tags(['widget'])
library;

import 'package:feature_audiobooks/feature_audiobooks.dart';
import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadNaFonts);

  group('AudiobooksBody', () {
    testWidgets('the list shows three books with their durations', (
      tester,
    ) async {
      await _Fixture.openList(tester: tester, resume: _Resume.basicTextAtEnd);

      expect(find.text('13:53:58'), findsOneWidget);
      expect(find.text('06:11:37'), findsOneWidget);
      expect(find.text('05:03:49'), findsOneWidget);
    });

    testWidgets('a started book shows its saved progress', (tester) async {
      final fixture = await _Fixture.openList(
        tester: tester,
        resume: _Resume.basicTextAtEnd,
      );

      expect(
        fixture.inRow(
          AudiobookId.basicText,
          find.text('Chapter 5 of 5 · 6:10 left'),
        ),
        findsOneWidget,
      );
      expect(
        fixture.inRow(AudiobookId.howAndWhy, find.textContaining('Chapter')),
        findsNothing,
      );
    });

    testWidgets('the list matches its golden', (tester) async {
      await _Fixture.openList(tester: tester, resume: _Resume.basicTextAtEnd);

      await expectGolden(finder: goldenTarget, name: 'audiobooks_list');
      await expectAccessible(tester);
    });

    testWidgets('tapping a row opens that book', (tester) async {
      final fixture = await _Fixture.openList(
        tester: tester,
        resume: _Resume.basicTextAtEnd,
      );

      await tester.tap(
        find.byKey(const Key('audiobook-row-step-working-guides')),
      );

      expect(fixture.opened, [AudiobookId.stepWorkingGuides]);
    });

    testWidgets('live progress while playing', (tester) async {
      final fixture = await _Fixture.openList(
        tester: tester,
        resume: _Resume.nothing,
      );

      await fixture.playHowAndWhyChapter(const TrackIndex(2));

      expect(
        fixture.inRow(
          AudiobookId.howAndWhy,
          find.text('Now playing · Chapter 3 of 5'),
        ),
        findsOneWidget,
      );
    });
  });

  group('BookBody', () {
    testWidgets('the continue row shows the resume chapter', (tester) async {
      await _Fixture.openBook(
        tester: tester,
        book: AudiobookId.basicText,
        resume: _Resume.basicTextAtFourth,
      );

      expect(find.byKey(const Key('book-continue-header')), findsOneWidget);
      expect(find.byKey(const Key('book-continue-3')), findsOneWidget);
      expect(find.byKey(const Key('book-chapters-header')), findsOneWidget);
      expect(find.text('Continue from 2:00 · 8:00 left'), findsNWidgets(2));
      expect(find.byKey(const Key('book-cover')), findsOneWidget);
    });

    testWidgets('the continue row matches its golden', (tester) async {
      await _Fixture.openBook(
        tester: tester,
        book: AudiobookId.basicText,
        resume: _Resume.basicTextAtFourth,
      );

      await expectGolden(finder: goldenTarget, name: 'book_continue');
      await expectAccessible(tester);
    });

    testWidgets('a new book has no continue row', (tester) async {
      await _Fixture.openBook(
        tester: tester,
        book: AudiobookId.howAndWhy,
        resume: _Resume.nothing,
      );

      expect(find.byKey(const Key('book-continue-header')), findsNothing);
      expect(find.byKey(const Key('book-chapter-0')), findsOneWidget);
    });

    group('tapping a chapter', () {
      testWidgets('starts it with the book cover', (tester) async {
        final fixture = await _Fixture.openBook(
          tester: tester,
          book: AudiobookId.basicText,
          resume: _Resume.nothing,
        );

        await fixture.tapChapter(const TrackIndex(2));

        expect(
          fixture.player,
          isA<PlayerActive>()
              .having(
                (active) => active.trackIndex,
                'index',
                const TrackIndex(2),
              )
              .having(
                (active) => active.playlist.cover,
                'cover',
                AudiobookId.basicText.playlistCover,
              ),
        );
      });

      testWidgets('shows the pause icon and a continue row', (tester) async {
        final fixture = await _Fixture.openBook(
          tester: tester,
          book: AudiobookId.basicText,
          resume: _Resume.nothing,
        );

        await fixture.tapChapter(const TrackIndex(2));

        expect(
          fixture.chapterIcon(chapter: const TrackIndex(2), icon: _Icon.pause),
          findsOneWidget,
        );
        expect(find.byKey(const Key('book-continue-2')), findsOneWidget);
      });

      testWidgets('again pauses it', (tester) async {
        final fixture = await _Fixture.openBook(
          tester: tester,
          book: AudiobookId.basicText,
          resume: _Resume.nothing,
        );
        await fixture.tapChapter(const TrackIndex(2));

        await fixture.tapChapter(const TrackIndex(2));

        expect(
          fixture.player,
          isA<PlayerActive>().having(
            (active) => active.status,
            'status',
            ActiveStatus.paused,
          ),
        );
        expect(
          fixture.chapterIcon(chapter: const TrackIndex(2), icon: _Icon.play),
          findsOneWidget,
        );
      });
    });

    testWidgets('a book that cannot be read shows an error', (tester) async {
      await _Fixture.openBook(
        tester: tester,
        book: AudiobookId.stepWorkingGuides,
        resume: _Resume.nothing,
        availability: _Availability.missing,
      );

      expect(find.text('The book could not be loaded.'), findsOneWidget);
      expect(find.byKey(const Key('book-cover')), findsOneWidget);
    });
  });
}

enum _Resume { nothing, basicTextAtEnd, basicTextAtFourth }

enum _Availability { readable, missing }

enum _Icon { play, pause }

final class _Fixture {
  _Fixture._({required this.tester, required this.harness});

  final WidgetTester tester;
  final TestContainer harness;
  final List<AudiobookId> opened = [];

  static Future<_Fixture> openList({
    required WidgetTester tester,
    required _Resume resume,
  }) async {
    final harness = _harnessFor(resume: resume);
    final fixture = _Fixture._(tester: tester, harness: harness);
    await pumpBooks(
      tester: tester,
      harness: harness,
      child: AudiobooksBody(onOpen: fixture.opened.add),
    );
    return fixture;
  }

  static Future<_Fixture> openBook({
    required WidgetTester tester,
    required AudiobookId book,
    required _Resume resume,
    _Availability availability = _Availability.readable,
  }) async {
    final harness = _harnessFor(resume: resume);
    switch (availability) {
      case _Availability.readable:
        break;
      case _Availability.missing:
        harness.audiobooks.serve(
          book: book,
          outcome: const Err(error: UnavailableFailure(what: 'missing')),
        );
    }
    await pumpBooks(
      tester: tester,
      harness: harness,
      child: BookBody(book: book),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  PlayerState get player => harness.read(mediaPlayerProvider);

  Finder inRow(AudiobookId book, Finder matching) => find.descendant(
    of: find.byKey(Key('audiobook-row-${book.playlistId.value}')),
    matching: matching,
  );

  Finder chapterIcon({required TrackIndex chapter, required _Icon icon}) =>
      find.descendant(
        of: find.byKey(Key('book-chapter-${chapter.position}')),
        matching: find.byKey(Key('chapter-icon-${icon.name}')),
      );

  Future<void> tapChapter(TrackIndex chapter) async {
    await tester.tap(find.byKey(Key('book-chapter-${chapter.position}')));
    await settleTaps(tester);
  }

  Future<void> playHowAndWhyChapter(TrackIndex index) => playIn(
    tester: tester,
    harness: harness,
    playlist: anAudiobook(
      id: AudiobookId.howAndWhy,
    ).playlist(cover: const NoCover()),
    index: index,
  );

  static TestContainer _harnessFor({required _Resume resume}) => booksHarness(
    storedValues: switch (resume) {
      _Resume.nothing => const {},
      _Resume.basicTextAtEnd => _saved(index: const TrackIndex(4)),
      _Resume.basicTextAtFourth => _saved(index: const TrackIndex(3)),
    },
  );

  static Map<String, String> _saved({required TrackIndex index}) =>
      aStoredResumePoint(
        id: AudiobookId.basicText.playlistId,
        point: aResumePoint(trackIndex: index),
      );
}
