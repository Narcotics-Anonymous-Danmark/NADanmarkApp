@Tags(['acceptance'])
library;

import 'package:feature_speaks/feature_speaks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/media.dart';
import '../support/pump_app.dart';
import '../support/speaks.dart';

void main() {
  group('Requirement: Feed', () {
    testWidgets('One feed failing still loads', (tester) async {
      final wordpress =
          feedOf(
            danish: [
              for (final city in ['Aarhus', 'Odense', 'Aalborg'])
                groupOf(
                  title: FeedText('KOKNA - $city'),
                  speaks: [entryOf(slug: SpeakSlug(city))],
                ),
            ],
          )..serve(
            language: SpeakLanguage.english,
            reply: const WordPressError(status: HttpStatus(500)),
          );

      await _Fixture.openServing(tester: tester, wordpress: wordpress);

      expect(pageText('3 speaks'), findsOneWidget);
      expect(pageText('Could not load the speaks'), findsNothing);
    });

    testWidgets('Both feeds failing is an error', (tester) async {
      final wordpress = WordPressMimic()
        ..serveBoth(reply: const WordPressError(status: HttpStatus(500)));

      await _Fixture.openServing(tester: tester, wordpress: wordpress);

      expect(pageText('Could not load the speaks'), findsOneWidget);
      expect(
        pageText('Check your internet connection and try again.'),
        findsOneWidget,
      );
      expect(pageText('TRY AGAIN'), findsOneWidget);
    });

    testWidgets('Try again reloads', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: WordPressMimic()
          ..serveBoth(reply: const WordPressUnreachable()),
      );

      await fixture.tryAgainWithSamplesServed();

      expect(pageText('12 speaks'), findsOneWidget);
    });

    testWidgets('Failed refresh keeps the list', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.refreshFailing();

      expect(fixture.requests, hasLength(4));
      expect(pageText('12 speaks'), findsOneWidget);
      expect(pageText('Could not load the speaks'), findsNothing);
    });

    testWidgets('requests carry the excerpt and Basic auth', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final requests = fixture.requests;

      expect(
        requests.map((request) => request.uri.queryParameters['excerpt[]']),
        ['NA-SPEAKS-DK', 'NA-SPEAKS-EN'],
      );
      expect(
        requests.map((request) => request.authorisation),
        everyElement(Authorisation.accepted),
      );
    });
  });

  group('Requirement: Text folding', () {
    testWidgets('Folding Danish letters', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: feedOf(
          danish: [
            groupOf(
              title: const FeedText('KOKNA'),
              speaks: [
                entryOf(
                  slug: const SpeakSlug('folded'),
                  location: const FeedText('  Åbnings-Speak  København '),
                ),
                entryOf(slug: const SpeakSlug('other')),
              ],
            ),
          ],
        ),
      );

      await fixture.search(text: const SearchInput('abnings-speak kobenhavn'));

      expect(pageText('1 speaks'), findsOneWidget);
      expect(speakRow(const SpeakSlug('folded')), findsOneWidget);
    });

    testWidgets('Tidy strips stray punctuation', (tester) async {
      await _Fixture.open(tester: tester);

      expect(
        inSpeakRow(_mette, find.text('Vilborg trin 10-11-12 · 13-02-2022')),
        findsOneWidget,
      );
    });
  });

  group('Requirement: Convention parsing', () {
    testWidgets('Convention with city', (tester) async {
      await _Fixture.open(tester: tester);

      expect(sectionHeader('KOKNA · København'), findsOneWidget);
    });

    testWidgets('Foreign speaks fold into the same convention', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      final kokna = fixture.listing.sections.singleWhere(
        (section) => section.convention.key == const ConventionKey('kokna'),
      );

      expect(
        kokna.speaks.map((speak) => speak.language).toSet(),
        {SpeakLanguage.danish, SpeakLanguage.english},
      );
      expect(sectionHeader('KOKNA · København'), findsOneWidget);
    });

    testWidgets('Shouty label is sentence-cased', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.scrollTo(finder: sectionHeader('Blandede speak'));

      expect(sectionHeader('Blandede speak'), findsOneWidget);
      expect(fixture.listing.sections, hasLength(5));
    });
  });

  group('Requirement: Date parsing', () {
    testWidgets('Full date', (tester) async {
      await _Fixture.open(tester: tester);

      expect(
        inSpeakRow(_mette, find.textContaining('13-02-2022')),
        findsOneWidget,
      );
    });

    testWidgets('Year from the file name', (tester) async {
      await _Fixture.open(tester: tester);

      expect(
        find.descendant(
          of: find.byKey(_openingRow),
          matching: find.text('KOKNA 30 · 2026'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Unknown date', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final viborg = fixture.listing.sections.singleWhere(
        (section) => section.convention.label.text == 'Viborg online møder',
      );

      expect(viborg.speaks.last.date, const UnknownDate());
      expect(viborg.speaks.last.date.sortKey, const SpeakSortKey(0));
    });
  });

  group('Requirement: Kind detection and speaker', () {
    testWidgets('Name carries the kind', (tester) async {
      await _Fixture.open(tester: tester);

      expect(inSpeakRow(_sigi, find.text('Sigi')), findsOneWidget);
      expect(
        inSpeakRow(_sigi, find.textContaining('Main speak')),
        findsOneWidget,
      );
    });

    testWidgets('Kind from the file name only', (tester) async {
      await _Fixture.open(tester: tester);

      expect(
        find.descendant(
          of: find.byKey(_openingRow),
          matching: find.text('Opening speak'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Requirement: Title, edition and meta lines', () {
    testWidgets('Meta with edition and year', (tester) async {
      await _Fixture.open(tester: tester);

      expect(
        inSpeakRow(_sigi, find.text('Main speak · KOKNA 30 · 2026')),
        findsOneWidget,
      );
    });

    testWidgets('Edition shortened by convention label', (tester) async {
      await _Fixture.open(
        tester: tester,
        storedValues: storedSpeakPoints([(_ase, speakPointAt(slug: _ase))]),
      );

      expect(
        find.descendant(
          of: continueRow(_ase),
          matching: find.text('Konvent-camp Skanderborg · 2015'),
        ),
        findsOneWidget,
      );
      expect(inSpeakRow(_ase, find.text('2015')), findsOneWidget);
    });
  });

  group('Requirement: Deduplication and catalog', () {
    testWidgets('Duplicate URL kept once', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      final sections = fixture.listing.sections;

      expect(pageText('12 speaks'), findsOneWidget);
      expect(
        sections
            .expand((section) => section.speaks)
            .where((speak) => speak.id == _sigi.url.id),
        hasLength(1),
      );
      expect(
        sections
            .singleWhere(
              (section) =>
                  section.convention.key ==
                  const ConventionKey('blandede speak'),
            )
            .speaks
            .map((speak) => speak.id),
        [_peter.url.id],
      );
    });

    testWidgets('Language words are searchable', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.search(text: const SearchInput('engelsk'));

      expect(fixture.titles, ['John', 'Sarah', 'Mike']);
    });

    testWidgets('Kind words in both languages are searchable', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.search(text: const SearchInput('hovedspeak'));

      expect(fixture.titles, ['John', 'Sigi', 'Main speak']);
    });
  });

  group('Requirement: Search', () {
    testWidgets('All terms must match', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.search(text: const SearchInput('kokna 2026'));

      expect(fixture.titles, ['John', 'Opening speak', 'Sigi']);
      expect(pageText('3 speaks'), findsOneWidget);
    });
  });

  group('Requirement: Filters and chips', () {
    testWidgets('Convention chip filters the list', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tap(key: const Key('speak-convention-kokna'));

      expect(
        fixture.listing.sections.map((section) => section.convention.key),
        [const ConventionKey('kokna')],
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('speak-filters')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Year options follow other filters', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openFilterPanel();
      await fixture.tap(key: const Key('speak-language-en'));

      expect(fixture.yearOptions.map((text) => text.data), [
        'All',
        '2026',
        '2024',
        '2022',
      ]);
    });

    testWidgets('Reset clears everything', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.search(text: const SearchInput('kokna'));
      await fixture.openFilterPanel();
      await fixture.tap(key: const Key('speak-language-da'));
      await fixture.tap(key: const Key('speak-year-2026'));
      await fixture.tap(key: const Key('speak-sort-name'));

      await fixture.tap(key: const Key('speak-panel-reset'));

      expect(fixture.filters.selection, SpeakSelection.initial);
      expect(fixture.filters.selection.sort, SpeakSort.newest);
      expect(fixture.filters.typed, const SearchInput(''));
      expect(fixture.searchFieldText, '');
      expect(pageText('12 speaks'), findsOneWidget);
    });
  });

  group('Requirement: Sorting and grouping', () {
    testWidgets('Newest first within a convention', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: feedOf(
          danish: [
            groupOf(
              title: const FeedText('KOKNA'),
              speaks: [
                entryOf(
                  slug: const SpeakSlug('unknown'),
                  name: const FeedText('Unknown'),
                  location: const FeedText('?'),
                  year: const FeedText('?'),
                ),
                entryOf(
                  slug: const SpeakSlug('old'),
                  name: const FeedText('Old'),
                  year: const FeedText('2025'),
                ),
                entryOf(
                  slug: const SpeakSlug('new'),
                  name: const FeedText('New'),
                ),
              ],
            ),
          ],
        ),
      );

      expect(fixture.titles, ['New', 'Old', 'Unknown']);
      expect(
        fixture.shown.map((speak) => speak.date.sortKey),
        const [SpeakSortKey(20260000), SpeakSortKey(20250000), SpeakSortKey(0)],
      );
    });

    testWidgets('Name sort folds Danish letters', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: feedOf(
          danish: [
            groupOf(
              title: const FeedText('KOKNA'),
              speaks: [
                for (final name in ['Åse', 'Bo', 'Anders'])
                  entryOf(slug: SpeakSlug(name), name: FeedText(name)),
              ],
            ),
          ],
        ),
      );

      await fixture.openFilterPanel();
      await fixture.tap(key: const Key('speak-sort-name'));

      expect(fixture.titles, ['Anders', 'Åse', 'Bo']);
    });

    testWidgets('Empty result state', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.search(text: const SearchInput('zzz'));

      expect(pageText('No speaks found'), findsOneWidget);
      expect(
        pageText('Try another search word, or reset the filters.'),
        findsOneWidget,
      );
      expect(pageText('RESET'), findsOneWidget);
    });
  });

  group('Requirement: Paging', () {
    testWidgets('Second page', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: feedOf(danish: manySpeaks()),
      );
      expect(fixture.shown, hasLength(40));

      await fixture.drag(by: const Offset(0, -100));
      expect(fixture.shown, hasLength(80));

      await fixture.drag(by: const Offset(0, -100));
      expect(fixture.shown, hasLength(80));

      await fixture.drag(by: const Offset(0, -3500));
      expect(fixture.shown, hasLength(100));
      expect(fixture.listing.more, MoreSpeaks.none);
    });

    testWidgets('a filter change starts again at the top', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: feedOf(danish: manySpeaks()),
      );
      await fixture.drag(by: const Offset(0, -2500));
      expect(fixture.offset, greaterThan(0));

      await fixture.search(text: const SearchInput('speaker'));

      expect(fixture.shown, hasLength(40));
      expect(fixture.offset, 0);
      expect(pageText('100 speaks'), findsOneWidget);
    });
  });

  group('Requirement: Continue listening', () {
    testWidgets('Most recent first, capped at ten', (tester) async {
      final fixture = await _Fixture.openServing(
        tester: tester,
        wordpress: feedOf(danish: manySpeaks(count: const RowCount(12))),
        storedValues: storedSpeakPoints([
          for (final index in List.generate(12, (index) => index))
            (
              SpeakSlug('many-$index'),
              speakPointAt(
                slug: SpeakSlug('many-$index'),
                updatedAt: Instant(DateTime.utc(2026, 1, index + 1)),
              ),
            ),
        ]),
      );

      final newest = fixture.topOf(finder: continueRow(_many11));
      final next = fixture.topOf(finder: continueRow(_many10));

      expect(continueRow(_many11), findsOneWidget);
      expect(continueRow(const SpeakSlug('many-2')), findsOneWidget);
      expect(continueRow(const SpeakSlug('many-1')), findsNothing);
      expect(continueRow(const SpeakSlug('many-0')), findsNothing);
      expect(newest, lessThan(next));
    });

    testWidgets('Swipe forgets the speak', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: storedSpeakPoints([
          (_anders, speakPointAt(slug: _anders)),
        ]),
      );

      await fixture.forget(slug: _anders);

      expect(continueRow(_anders), findsNothing);
      expect(fixture.resumePointOf(slug: _anders), const NotStarted());
      expect(fixture.resumeIndex.points, isEmpty);
    });
  });

  group('Requirement: Rows and playback', () {
    testWidgets('Tap plays the speak', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tapRow(slug: _sigi);

      final active = fixture.active;
      expect(active.playlist.id, _sigi.url.id);
      expect(active.playlist.kind, PlaylistKind.speak);
      expect(active.playlist.title, const PlaylistTitle('KOKNA - København'));
      expect(active.playlist.cover, speakCover);
      expect(
        active.track.title,
        const TrackTitle('Sigi · Main speak · KOKNA 30 · 2026'),
      );
      expect(find.byKey(const Key('docked-player')), findsOneWidget);
    });

    testWidgets('Tapping the active row pauses', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tapRow(slug: _sigi);
      expect(fixture.active.status, ActiveStatus.playing);
      expect(
        inSpeakRow(_sigi, find.byKey(const Key('speak-icon-pause'))),
        findsOneWidget,
      );

      await fixture.tapRow(slug: _sigi);
      expect(fixture.active.status, ActiveStatus.paused);
      expect(
        inSpeakRow(_sigi, find.byKey(const Key('speak-icon-play'))),
        findsOneWidget,
      );
    });

    testWidgets('A speak shows its length and can be scrubbed', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        length: _Length.tenMinutes,
      );

      await fixture.tapRow(slug: _sigi);
      expect(dockedText(tester, const Key('na-scrubber-length')), '10:00');

      await fixture.scrubToMiddle();
      expect(fixture.seeks, [const Duration(minutes: 5)]);
      expect(fixture.active.position, const Duration(minutes: 5));
      expect(
        fixture.storedPositionOf(slug: _sigi),
        const Duration(minutes: 5),
      );
    });

    testWidgets('Active row shows live progress', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        length: _Length.tenMinutes,
      );

      await fixture.listen(slug: _sigi, during: const Duration(minutes: 2));

      expect(
        inSpeakRow(_sigi, find.text('Now playing · 2:00 / 10:00')),
        findsOneWidget,
      );
    });

    testWidgets('Progress refreshes when the player closes', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        length: _Length.tenMinutes,
      );

      await fixture.listenThenClose(
        slug: _sigi,
        during: const Duration(minutes: 4, seconds: 10),
      );

      expect(fixture.player, const PlayerIdle());
      expect(
        inSpeakRow(_sigi, find.text('Continue from 4:10 · 5:50 left')),
        findsOneWidget,
      );
      expect(continueRow(_sigi), findsOneWidget);
    });
  });
}

const SpeakSlug _sigi = SpeakSlug('kokna-30-hovedspeak-sigi');
const SpeakSlug _anders = SpeakSlug('kokna-27-anders');
const SpeakSlug _ase = SpeakSlug('camp-2015-ase');
const SpeakSlug _mette = SpeakSlug('viborg-mette');
const SpeakSlug _peter = SpeakSlug('aalborg-peter');
const SpeakSlug _many10 = SpeakSlug('many-10');
const SpeakSlug _many11 = SpeakSlug('many-11');

const Key _openingRow = Key(
  'speak-row-https://audio.test/speaks/KOKNA 30 2026 åbningsspeak.wav',
);

enum _Length { reported, tenMinutes }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required AppHarness app,
    required WordPressMimic wordpress,
  }) : _tester = tester,
       _app = app,
       _wordpress = wordpress;

  final WidgetTester _tester;
  final AppHarness _app;
  final WordPressMimic _wordpress;

  static Future<_Fixture> open({
    required WidgetTester tester,
    Map<String, String> storedValues = const {},
    _Length length = _Length.reported,
  }) => openServing(
    tester: tester,
    wordpress: WordPressMimic(),
    storedValues: storedValues,
    length: length,
  );

  static Future<_Fixture> openServing({
    required WidgetTester tester,
    required WordPressMimic wordpress,
    Map<String, String> storedValues = const {},
    _Length length = _Length.reported,
  }) async {
    final page = await pumpSpeaksPage(
      tester: tester,
      wordpress: wordpress,
      storedValues: storedValues,
    );
    switch (length) {
      case _Length.reported:
        break;
      case _Length.tenMinutes:
        page.app.engine.reportedLength = const KnownLength(
          duration: Duration(minutes: 10),
        );
    }
    return _Fixture._(tester: tester, app: page.app, wordpress: wordpress);
  }

  static final Finder _results = find.descendant(
    of: find.byType(SpeaksResults),
    matching: find.byType(Scrollable),
  );

  List<WordPressRequest> get requests => _wordpress.requests;

  SpeakListing get listing => listingIn(_app);

  List<Speak> get shown => listing.sections.single.speaks;

  List<String> get titles => listedTitles(_app);

  SpeakFilters get filters => _app.container.read(speakFiltersProvider);

  String get searchFieldText => _tester
      .widget<EditableText>(inPage(find.byType(EditableText)))
      .controller
      .text;

  Iterable<Text> get yearOptions => _tester.widgetList<Text>(
    find.descendant(
      of: find.byKey(const Key('speak-years')),
      matching: find.byType(Text),
    ),
  );

  double get offset => speaksOffset(_tester);

  PlayerState get player => playerOf(_app);

  PlayerActive get active => activeOf(_app);

  List<Duration> get seeks => _app.engine.seeks;

  ResumeIndex get resumeIndex => storedIndex(_app, kind: PlaylistKind.speak);

  ResumeState resumePointOf({required SpeakSlug slug}) =>
      storedPoint(_app, kind: PlaylistKind.speak, id: slug.url.id);

  Duration storedPositionOf({required SpeakSlug slug}) =>
      storedPosition(_app, kind: PlaylistKind.speak, id: slug.url.id);

  double topOf({required Finder finder}) => _tester.getTopLeft(finder).dy;

  Future<void> search({required SearchInput text}) =>
      searchFor(_tester, _app, text);

  Future<void> tap({required Key key}) => tapVisible(_tester, key);

  Future<void> openFilterPanel() => openFilters(_tester);

  Future<void> drag({required Offset by}) => dragList(_tester, by);

  Future<void> scrollTo({required Finder finder}) =>
      _tester.scrollUntilVisible(finder, 300, scrollable: _results);

  Future<void> tryAgainWithSamplesServed() async {
    _wordpress
      ..serve(
        language: SpeakLanguage.danish,
        reply: SpeakGroups(groups: sampleDanishSpeaks),
      )
      ..serve(
        language: SpeakLanguage.english,
        reply: SpeakGroups(groups: sampleEnglishSpeaks),
      );
    await _tester.tap(pageText('TRY AGAIN'));
    await _settle();
  }

  Future<void> refreshFailing() async {
    _wordpress.serveBoth(reply: const WordPressError(status: HttpStatus(500)));
    await drag(by: const Offset(0, 600));
  }

  Future<void> forget({required SpeakSlug slug}) async {
    await _tester.drag(continueRow(slug), const Offset(-250, 0));
    await _tester.pumpAndSettle();
    await _tester.tap(pageText('Remove from list'));
    await _settle();
  }

  Future<void> tapRow({required SpeakSlug slug}) async {
    await _tester.tap(speakRow(slug));
    await _settle();
  }

  Future<void> listen({
    required SpeakSlug slug,
    required Duration during,
  }) async {
    await _startListening(slug: slug, during: during);
    await settle(_tester);
  }

  Future<void> listenThenClose({
    required SpeakSlug slug,
    required Duration during,
  }) async {
    await _startListening(slug: slug, during: during);
    await _tester.tap(find.byKey(const Key('player-close')));
    await _settle();
  }

  Future<void> scrubToMiddle() async {
    final track = _tester.getRect(find.byKey(const Key('na-scrubber-track')));
    final gesture = await _tester.startGesture(
      Offset(track.left + 8, track.center.dy),
    );
    await gesture.moveTo(
      Offset(track.left + 8 + (track.width - 16) / 2, track.center.dy),
    );
    await gesture.up();
    await _settle();
  }

  Future<void> _startListening({
    required SpeakSlug slug,
    required Duration during,
  }) async {
    await _tester.tap(speakRow(slug));
    await drain(_tester);
    await advance(_app, _tester, during);
  }

  Future<void> _settle() async {
    await drain(_tester);
    await settle(_tester);
  }
}
