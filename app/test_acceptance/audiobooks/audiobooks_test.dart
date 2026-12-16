@Tags(['acceptance'])
library;

import 'package:feature_audiobooks/feature_audiobooks.dart';
import 'package:feature_media_player/feature_media_player.dart';
import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';

import '../support/media.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: The three books', () {
    testWidgets('Chapter counts', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.chapterCounts, const [
        ChapterCount(97),
        ChapterCount(39),
        ChapterCount(13),
      ]);
    });

    testWidgets('Totals match the chapters', (tester) async {
      await _Fixture.open(tester: tester);

      expect(
        _Fixture.inRow(book: basicText, matching: find.text('13:53:58')),
        findsOneWidget,
      );
      expect(
        _Fixture.inRow(book: howAndWhy, matching: find.text('06:11:37')),
        findsOneWidget,
      );
      expect(
        _Fixture.inRow(
          book: _stepWorkingGuides,
          matching: find.text('05:03:49'),
        ),
        findsOneWidget,
      );
      expect(
        AudiobookId.values.map((book) => _Fixture.sumOfChapters(book: book)),
        AudiobookId.values.map((book) => book.total.length.orZero),
      );
    });
  });

  group('Requirement: Book page', () {
    testWidgets('Continue row shows the resume chapter', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: savedAt(index: const TrackIndex(10)),
      );

      await fixture.showBook(book: basicText);

      expect(pageText('Continue listening'), findsOneWidget);
      expect(_continueRow, findsOneWidget);
      expect(
        find.descendant(
          of: _continueRow,
          matching: find.text(
            bundledBook(AudiobookId.basicText).chapters[10].title.text,
          ),
        ),
        findsOneWidget,
      );
      expect(pageText('Chapters'), findsOneWidget);
      expect(find.byKey(const Key('book-chapter-0')), findsOneWidget);
    });

    testWidgets('No continue row for a new book', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.showBook(book: howAndWhy);

      expect(pageText('Continue listening'), findsNothing);
      expect(find.byKey(const Key('book-chapter-0')), findsOneWidget);
    });

    testWidgets('Book that cannot be read', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/home'),
        library: _Library.stepWorkingGuidesMissing,
      );

      await fixture.openAudiobooksFromMenu();
      await fixture.showBook(book: _stepWorkingGuides);

      expect(pageText('The book could not be loaded.'), findsOneWidget);
    });
  });

  group('Requirement: Back behaviour', () {
    testWidgets('System back returns to the list', (tester) async {
      await _Fixture.open(
        tester: tester,
        location: const RoutePath('/step-working-guides'),
      );

      await pressBack(tester);

      expect(find.byKey(const Key('audiobook-row-basic-text')), findsOneWidget);
    });

    testWidgets('Header back keeps playing', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/how-and-why'),
      );
      await fixture.playChapter(index: const TrackIndex(1));

      await fixture.tapBack();

      expect(
        find.byKey(const Key('audiobook-row-how-and-why')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('docked-player')), findsOneWidget);
      expect(fixture.status, ActiveStatus.playing);
    });
  });

  group('Requirement: Refresh on return', () {
    testWidgets('Progress updates after listening', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.showBook(book: basicText);
      await fixture.playChapter(index: const TrackIndex(0));

      await fixture.listenThenStop(by: const Duration(seconds: 50));
      await fixture.tapBack();

      expect(
        _Fixture.inRow(
          book: basicText,
          matching: find.textContaining('Chapter 1 of 97 · '),
        ),
        findsOneWidget,
      );
      expect(
        _Fixture.inRow(book: basicText, matching: find.textContaining(' left')),
        findsOneWidget,
      );
    });

    testWidgets('Finishing a book removes its progress', (tester) async {
      final last = TrackIndex(
        bundledBook(AudiobookId.stepWorkingGuides).chapters.length - 1,
      );
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: savedAt(book: AudiobookId.stepWorkingGuides, index: last),
      );
      expect(
        _Fixture.inRow(
          book: _stepWorkingGuides,
          matching: find.textContaining('Chapter 13 of 13'),
        ),
        findsOneWidget,
      );
      await fixture.showBook(book: _stepWorkingGuides);
      await fixture.playChapter(index: last);

      await fixture.finishTrack();
      await fixture.tapBack();

      expect(
        _Fixture.inRow(
          book: _stepWorkingGuides,
          matching: find.textContaining('Chapter'),
        ),
        findsNothing,
      );
    });
  });
}

const PlaylistId _stepWorkingGuides = PlaylistId('step-working-guides');

final Finder _continueRow = find.byKey(const Key('book-continue-10'));

enum _Library { bundled, stepWorkingGuidesMissing }

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    RoutePath location = audiobooksPath,
    Map<String, String> storedValues = const {},
    _Library library = _Library.bundled,
  }) async {
    final app = await pumpAt(
      tester: tester,
      location: location,
      storedValues: storedValues,
    );
    addTearDown(app.dispose);
    switch (library) {
      case _Library.bundled:
        break;
      case _Library.stepWorkingGuidesMissing:
        app.container.audiobooks.serve(
          book: AudiobookId.stepWorkingGuides,
          outcome: const Err(error: UnavailableFailure(what: 'missing')),
        );
    }
    return _Fixture._(tester: tester, app: app);
  }

  static Finder inRow({required PlaylistId book, required Finder matching}) =>
      find.descendant(
        of: find.byKey(Key('audiobook-row-${book.value}')),
        matching: matching,
      );

  static Duration sumOfChapters({required AudiobookId book}) => bundledBook(
    book,
  ).chapterLengths.fold(Duration.zero, (sum, length) => sum + length.orZero);

  Iterable<ChapterCount> get chapterCounts => AudiobookId.values.map(
    (book) => switch (_app.container.read(audiobookProvider(book))) {
      Loaded(:final value) => ChapterCount(value.chapters.length),
      Loading() || Failed() => fail('${book.name} is not loaded'),
    },
  );

  ActiveStatus get status => activeOf(_app).status;

  Future<void> showBook({required PlaylistId book}) => openBook(_tester, book);

  Future<void> openAudiobooksFromMenu() async {
    await openMenu(_tester);
    await _tester.tap(find.byKey(const Key('menu-audiobooks')));
    await settle(_tester);
  }

  Future<void> playChapter({required TrackIndex index}) =>
      tapChapter(_tester, index);

  Future<void> tapBack() async {
    await _tester.tap(find.byKey(const Key('back-button')));
    await settle(_tester);
  }

  Future<void> listenThenStop({required Duration by}) async {
    await advance(_app, _tester, by);
    await _tester.runAsync(
      () => _app.container.read(mediaPlayerProvider.notifier).stop(),
    );
    await drain(_tester);
  }

  Future<void> finishTrack() async {
    _app.engine.finish();
    await drain(_tester);
  }
}
