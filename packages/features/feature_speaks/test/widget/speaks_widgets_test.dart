@Tags(['widget'])
library;

import 'package:feature_speaks/feature_speaks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadNaFonts);

  group('the loaded list', () {
    testWidgets('shows sections, counts and meta lines', (tester) async {
      final fixture = _Fixture(tester: tester);

      await fixture.show();

      expect(find.text('12 speaks'), findsOneWidget);
      expect(find.text('KOKNA · København'), findsOneWidget);
      expect(
        inRow(_sigi, find.text('Main speak · KOKNA 30 · 2026')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('speak-convention-kokna')), findsOneWidget);
      expect(find.byKey(const Key('speak-continue')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'speaks_list');
      await expectAccessible(tester);
    });

    testWidgets('localises kind titles in Danish', (tester) async {
      final fixture = _Fixture(tester: tester);

      await fixture.show(language: Language.danish);

      expect(find.text('Åbningsspeak'), findsOneWidget);
      expect(find.text('12 speaks'), findsOneWidget);
      expect(find.text('Filtre'), findsOneWidget);
    });
  });

  group('loading', () {
    testWidgets('shows placeholder rows', (tester) async {
      final fixture = _Fixture(tester: tester)..holdDanish();

      await fixture.startShowing();

      expect(find.byType(NaSkeletonRow), findsNWidgets(8));
    });

    testWidgets('drops the placeholder rows once loaded', (tester) async {
      final fixture = _Fixture(tester: tester);
      final hold = fixture.holdDanish();
      await fixture.startShowing();

      hold.release();
      await fixture.finishLoading();

      expect(find.byType(NaSkeletonRow), findsNothing);
    });

    testWidgets('a failed load offers to try again', (tester) async {
      final fixture = _Fixture(tester: tester, feeds: _Feeds.bothFail);

      await fixture.show();

      expect(find.text('Could not load the speaks'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'speaks_failed');
      await expectAccessible(tester);
    });

    testWidgets('trying again loads the speaks', (tester) async {
      final fixture = _Fixture(tester: tester, feeds: _Feeds.bothFail);
      await fixture.show();

      await fixture.retryWithDanishServed();

      expect(find.text('9 speaks'), findsOneWidget);
    });

    testWidgets('pulling down refreshes the feed', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();

      await fixture.drag(offset: const Offset(0, 600));

      expect(fixture.loads, const CallCount(4));
      expect(find.text('12 speaks'), findsOneWidget);
    });

    testWidgets('the first page shows no more button', (tester) async {
      final fixture = _Fixture(tester: tester, feeds: _Feeds.many);

      await fixture.show();

      expect(find.byKey(const Key('speaks-more')), findsNothing);
      expect(fixture.shown, ShownCount.firstPage);
    });

    testWidgets('scrolling to the end loads the next page', (tester) async {
      final fixture = _Fixture(tester: tester, feeds: _Feeds.many);
      await fixture.show();

      await fixture.drag(offset: const Offset(0, -1500));

      expect(fixture.shown, const ShownCount(80));
      expect(find.byKey(const Key('speaks-more')), findsNothing);
    });
  });

  group('the filter panel', () {
    testWidgets('opens from the filter button', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();

      await fixture.tap(key: _filters);

      expect(find.byKey(_panel), findsOneWidget);
      expect(find.byKey(const Key('speak-only-started')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'speaks_filters');
      await expectAccessible(tester);
    });

    testWidgets('filters by language and counts the filter', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.tap(key: _filters);

      await fixture.tap(key: const Key('speak-language-en'));

      expect(find.text('3 speaks'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(_filters), matching: find.text('1')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('speak-year-2026')), findsOneWidget);
      expect(find.byKey(const Key('speak-year-2015')), findsNothing);
    });

    testWidgets('a year and the name sort narrow the list', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.tap(key: _filters);
      await fixture.tap(key: const Key('speak-language-en'));

      await fixture.tapAll(
        keys: const [Key('speak-year-2022'), Key('speak-sort-name')],
      );

      expect(find.text('1 speaks'), findsOneWidget);
    });

    testWidgets('reset clears the filters', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.tap(key: _filters);
      await fixture.tap(key: const Key('speak-language-en'));
      await fixture.tapAll(
        keys: const [Key('speak-year-2022'), Key('speak-sort-name')],
      );

      await fixture.tap(key: const Key('speak-panel-reset'));

      expect(find.text('12 speaks'), findsOneWidget);
      expect(fixture.selection, SpeakSelection.initial);
    });

    testWidgets('close hides the panel', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.tap(key: _filters);

      await fixture.tap(key: const Key('speak-panel-close'));

      expect(find.byKey(_panel), findsNothing);
    });
  });

  group('convention chips', () {
    testWidgets('a chip filters the list', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();

      await fixture.tapChip(key: const Key('speak-convention-eccna'));

      expect(find.text('1 speaks'), findsOneWidget);
    });

    testWidgets('All clears the chips', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.tapChip(key: const Key('speak-convention-eccna'));

      await fixture.tapChip(key: const Key('speak-convention-all'));

      expect(find.text('12 speaks'), findsOneWidget);
    });
  });

  group('searching', () {
    testWidgets('typing searches after the debounce', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();

      await fixture.search(text: const SearchInput('engelsk'));

      expect(find.text('3 speaks'), findsOneWidget);
      expect(rowOf(_mette), findsNothing);
    });

    testWidgets('a search without matches offers to reset', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();

      await fixture.search(text: const SearchInput('zzz'));

      expect(find.text('No speaks found'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'speaks_empty');
    });

    testWidgets('reset shows every speak and clears the query', (
      tester,
    ) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.search(text: const SearchInput('zzz'));

      await fixture.tapText(text: const NaLabel('RESET'));

      expect(find.text('12 speaks'), findsOneWidget);
      expect(fixture.query, '');
    });
  });

  group('continue rows', () {
    testWidgets('show the meta line and the progress', (tester) async {
      final fixture = _Fixture(tester: tester, started: _Started.anders);

      await fixture.show();

      expect(_continueRow, findsOneWidget);
      expect(
        find.descendant(
          of: _continueRow,
          matching: find.text('KOKNA 27 · 2023'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _continueRow,
          matching: find.text('Continue from 4:10 · 5:50 left'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('are counted by the only started filter', (tester) async {
      final fixture = _Fixture(tester: tester, started: _Started.anders);
      await fixture.show();

      await fixture.tap(key: _filters);

      expect(find.text('Only started (1)'), findsOneWidget);
    });

    testWidgets('stay in place after the panel closes', (tester) async {
      final fixture = _Fixture(tester: tester, started: _Started.anders);
      await fixture.show();

      await fixture.tap(key: _filters);
      await fixture.tap(key: _filters);

      await expectGolden(finder: goldenTarget, name: 'speaks_continue');
      await expectAccessible(tester);
    });

    testWidgets('can be removed', (tester) async {
      final fixture = _Fixture(tester: tester, started: _Started.anders);
      await fixture.show();

      await fixture.removeContinueRow();

      expect(_continueRow, findsNothing);
      expect(
        fixture.storedKeys,
        isNot(contains(PlaylistKind.speak.pointKey(id: speakId(_anders)).name)),
      );
    });
  });

  group('playing', () {
    testWidgets('tapping a row plays it', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();

      await fixture.tapRow(slug: _sigi);

      expect(
        fixture.player,
        isA<PlayerActive>()
            .having((active) => active.playlist.id, 'id', speakId(_sigi))
            .having(
              (active) => active.playlist.kind,
              'kind',
              PlaylistKind.speak,
            ),
      );
      expect(
        inRow(_sigi, find.byKey(const Key('speak-icon-pause'))),
        findsOne,
      );
      expect(inRow(_sigi, find.textContaining('Now playing')), findsOneWidget);
    });

    testWidgets('tapping the playing row pauses it', (tester) async {
      final fixture = _Fixture(tester: tester);
      await fixture.show();
      await fixture.tapRow(slug: _sigi);

      await fixture.tapRow(slug: _sigi);

      expect(inRow(_sigi, find.byKey(const Key('speak-icon-play'))), findsOne);
    });
  });
}

const SpeakSlug _sigi = SpeakSlug('kokna-30-hovedspeak-sigi');
const SpeakSlug _anders = SpeakSlug('kokna-27-anders');
const SpeakSlug _mette = SpeakSlug('viborg-mette');

const Key _filters = Key('speak-filters');
const Key _panel = Key('speak-filter-panel');

final Finder _continueRow = find.byKey(
  Key('speak-continue-${_anders.url.value}'),
);

enum _Feeds { sample, bothFail, many }

enum _Started { none, anders }

final class _Fixture {
  factory _Fixture({
    required WidgetTester tester,
    _Feeds feeds = _Feeds.sample,
    _Started started = _Started.none,
  }) {
    final harness = speaksHarness(
      storedValues: switch (started) {
        _Started.none => const {},
        _Started.anders => storedSpeakPoints([(_anders, aSpeakPoint())]),
      },
    );
    switch (feeds) {
      case _Feeds.sample:
        break;
      case _Feeds.bothFail:
        harness.speaksFeed.failBoth();
      case _Feeds.many:
        harness.speaksFeed
          ..serve(
            language: SpeakLanguage.danish,
            outcome: Ok(
              value: feedGroupsOf(
                dtos: manySpeaks(),
                language: SpeakLanguage.danish,
              ),
            ),
          )
          ..serve(
            language: SpeakLanguage.english,
            outcome: const Ok(value: []),
          );
    }
    return _Fixture._(tester: tester, harness: harness);
  }

  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  final WidgetTester _tester;
  final TestContainer _harness;

  CallCount get loads => _harness.speaksFeed.loads;

  ShownCount get shown => _harness.read(speakFiltersProvider).shown;

  SpeakSelection get selection => _harness.read(speakFiltersProvider).selection;

  PlayerState get player => playerOf(_harness);

  Iterable<String> get storedKeys => _harness.storage.snapshot.keys;

  String get query =>
      _tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  FeedHold holdDanish() =>
      _harness.speaksFeed.hold(language: SpeakLanguage.danish);

  Future<void> show({Language language = Language.english}) =>
      pumpSpeaks(tester: _tester, harness: _harness, language: language);

  Future<void> startShowing() => pumpFeature(
    tester: _tester,
    harness: _harness,
    language: Language.english,
    child: const SpeaksBody(),
  );

  Future<void> finishLoading() => settle(_tester);

  Future<void> retryWithDanishServed() async {
    _harness.speaksFeed.serve(
      language: SpeakLanguage.danish,
      outcome: Ok(
        value: feedGroupsOf(
          dtos: sampleDanishSpeaks,
          language: SpeakLanguage.danish,
        ),
      ),
    );
    await _tester.tap(find.text('TRY AGAIN'));
    await finishLoading();
  }

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> tapAll({required List<Key> keys}) async {
    for (final key in keys) {
      await _tester.tap(find.byKey(key));
    }
    await _tester.pumpAndSettle();
  }

  Future<void> tapText({required NaLabel text}) async {
    await _tester.tap(find.text(text.value));
    await _tester.pumpAndSettle();
  }

  Future<void> tapChip({required Key key}) async {
    await _tester.ensureVisible(find.byKey(key));
    await _tester.pumpAndSettle();
    await tap(key: key);
  }

  Future<void> tapRow({required SpeakSlug slug}) async {
    await _tester.tap(rowOf(slug));
    await finishLoading();
  }

  Future<void> search({required SearchInput text}) =>
      typeQuery(_tester, _harness, text);

  Future<void> drag({required Offset offset}) async {
    await _tester.drag(
      find.descendant(
        of: find.byType(SpeaksResults),
        matching: find.byType(Scrollable),
      ),
      offset,
    );
    await finishLoading();
  }

  Future<void> removeContinueRow() async {
    await _tester.drag(_continueRow, const Offset(-200, 0));
    await _tester.pumpAndSettle();
    await _tester.tap(find.text('Remove from list'));
    await finishLoading();
  }
}
