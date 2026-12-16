@Tags(['unit'])
library;

import 'package:feature_speaks/feature_speaks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('SpeaksCatalogLoader', () {
    test('both feeds load into one ready catalogue', () async {
      final fixture = _Fixture();

      final state = await fixture.load();

      expect(state, isA<CatalogReady>());
      expect(state.catalogOrEmpty.speaks, hasLength(12));
    });

    test('Danish speaks come first', () async {
      final fixture = _Fixture();

      final speaks = (await fixture.load()).catalogOrEmpty.speaks;

      expect(speaks.first.language, SpeakLanguage.danish);
      expect(speaks.last.language, SpeakLanguage.english);
    });

    test('both feeds are fetched', () async {
      final fixture = _Fixture();

      await fixture.load();

      expect(fixture.loads, const CallCount(2));
    });

    test('one feed failing still loads', () async {
      final fixture = _Fixture(feeds: _Feeds.englishFails);

      final speaks = (await fixture.load()).catalogOrEmpty.speaks;

      expect(speaks, hasLength(9));
      expect(speaks.map((speak) => speak.language).toSet(), {
        SpeakLanguage.danish,
      });
    });

    test('both feeds failing fails with the Danish failure', () async {
      final fixture = _Fixture(feeds: _Feeds.bothFail);

      final state = await fixture.load();

      expect(state, const CatalogFailed(failure: NetworkFailure(detail: 'da')));
      expect(fixture.catalog, SpeakCatalog.empty);
    });

    test('try again after a failure loads again', () async {
      final fixture = _Fixture(feeds: _Feeds.bothFail);
      await fixture.load();

      final reload = fixture.retryWithDanishServed();
      final during = fixture.state;
      await reload;

      expect(during, const CatalogLoading());
      expect(fixture.catalog.speaks, hasLength(9));
    });

    test('a refresh shows progress', () async {
      final fixture = _Fixture();
      final loaded = await fixture.load();
      final hold = fixture.failAndHoldDanish();

      final reload = fixture.reload();
      final during = fixture.state;
      hold.release();
      await reload;

      expect(
        during,
        CatalogReady(
          catalog: loaded.catalogOrEmpty,
          refresh: RefreshState.refreshing,
        ),
      );
    });

    test(
      'a failed refresh keeps the list and ignores a second reload',
      () async {
        final fixture = _Fixture();
        final loaded = await fixture.load();
        final hold = fixture.failAndHoldDanish();

        final reload = fixture.reload();
        await fixture.reload();
        hold.release();
        await reload;

        expect(
          fixture.state,
          CatalogReady(
            catalog: loaded.catalogOrEmpty,
            refresh: RefreshState.idle,
          ),
        );
        expect(fixture.loads, const CallCount(4));
      },
    );

    test('a reload while loading is ignored and the cache is reused', () async {
      final fixture = _Fixture()..open();

      await fixture.reloadWhileLoading();

      expect(fixture.loads, const CallCount(2));
    });

    test('kind words hold the labels of both languages', () {
      expect(
        SpeakTexts.kindWords(),
        const SpeakKindWords(
          opening: FoldedText('abningsspeak opening speak'),
          main: FoldedText('hovedspeak main speak'),
          closing: FoldedText('afslutningsspeak closing speak'),
        ),
      );
    });
  });

  group('SpeakFiltersController', () {
    test('typing shows the text at once', () {
      final fixture = _Fixture();

      fixture.controller.type(text: const SearchInput('kokna'));

      expect(fixture.filters.typed, const SearchInput('kokna'));
      expect(fixture.filters.selection.query, const SearchInput(''));
    });

    test('the query is not applied before 200 ms', () {
      final fixture = _Fixture();
      fixture.controller.type(text: const SearchInput('kokna'));

      fixture.advance(by: const Duration(milliseconds: 199));

      expect(fixture.filters.selection.query, const SearchInput(''));
    });

    test('the query is applied after 200 ms', () {
      final fixture = _Fixture();
      fixture.controller.type(text: const SearchInput('kokna'));

      fixture
        ..advance(by: const Duration(milliseconds: 199))
        ..advance(by: const Duration(milliseconds: 1));

      expect(fixture.filters.selection.query, const SearchInput('kokna'));
    });

    test('toggles add and remove values', () {
      final fixture = _Fixture();

      fixture.controller
        ..toggleLanguage(language: SpeakLanguage.english)
        ..toggleConvention(convention: const ConventionKey('kokna'))
        ..toggleYear(year: const SpeakYear(2026))
        ..toggleYear(year: const SpeakYear(2025))
        ..toggleYear(year: const SpeakYear(2026))
        ..toggleOnlyStarted()
        ..sortBy(sort: SpeakSort.name);

      expect(
        fixture.filters.selection,
        const SpeakSelection(
          query: SearchInput(''),
          languages: {SpeakLanguage.english},
          conventions: {ConventionKey('kokna')},
          years: {SpeakYear(2025)},
          onlyStarted: OnlyStarted.on,
          sort: SpeakSort.name,
        ),
      );
    });

    test('toggles reset the pages', () {
      final fixture = _Fixture();

      fixture.controller
        ..showMore(after: ShownCount.firstPage)
        ..toggleLanguage(language: SpeakLanguage.english)
        ..toggleConvention(convention: const ConventionKey('kokna'))
        ..toggleYear(year: const SpeakYear(2025))
        ..toggleOnlyStarted()
        ..sortBy(sort: SpeakSort.name);

      expect(fixture.filters.shown, ShownCount.firstPage);
    });

    test('clearing drops every filter but the sort', () {
      final fixture = _Fixture()..chooseFiltersAndSortByName();

      fixture.controller
        ..clearLanguages()
        ..clearConventions()
        ..clearYears()
        ..toggleOnlyStarted();

      expect(
        fixture.filters.selection,
        SpeakSelection.initial.withSort(sort: SpeakSort.name),
      );
    });

    test('reset clears everything and drops a pending query', () {
      final fixture = _Fixture();

      fixture.controller
        ..toggleLanguage(language: SpeakLanguage.danish)
        ..type(text: const SearchInput('sigi'))
        ..reset();
      fixture.advance(by: SpeakFilters.queryDelay);

      expect(fixture.filters.typed, const SearchInput(''));
      expect(fixture.filters.selection, SpeakSelection.initial);
    });

    test('show more adds one page per position', () {
      final fixture = _Fixture();

      fixture.controller
        ..showMore(after: ShownCount.firstPage)
        ..showMore(after: ShownCount.firstPage);

      expect(fixture.filters.shown, const ShownCount(80));
    });

    test('the panel opens', () {
      final fixture = _Fixture();

      fixture.controller.togglePanel();

      expect(fixture.filters.panel, FilterPanel.open);
    });

    test('the panel closes', () {
      final fixture = _Fixture()..openPanel();

      fixture.controller.togglePanel();

      expect(fixture.filters.panel, FilterPanel.closed);
    });

    test('filters and selections compare by value', () {
      expect(
        SpeakFilters.initial,
        SpeakFilters.initial.withShown(shown: ShownCount.firstPage),
      );
      expect(SpeakFilters.initial.toString(), contains('newest'));
      expect(
        SpeakSelection.initial.hashCode,
        SpeakSelection.initial.withQuery(query: const SearchInput('')).hashCode,
      );
      expect(const SearchInput('  ').presence, TextPresence.blank);
    });
  });

  group('SpeakListing', () {
    test('Newest first within a convention', () {
      final listing = sampleSpeakCatalog().listed();

      expect(listing.sectionNames, [
        'KOKNA · København',
        'Konvent-camp Skanderborg',
        'Viborg online møder',
        'Blandede speak',
        'ECCNA',
      ]);
      expect(listing.titles.take(6), [
        'John',
        'Opening speak',
        'Sigi',
        'Louise',
        'Sarah',
        'Anders',
      ]);
      expect(listing.titles.skip(8).take(2), ['Mette', 'Main speak']);
    });

    test('the full listing has no more pages and no filters', () {
      final listing = sampleSpeakCatalog().listed();

      expect(listing.matchCount, const SpeakCount(12));
      expect(listing.more, MoreSpeaks.none);
      expect(listing.inUse, FiltersInUse.no);
    });

    test('oldest first keeps unknown dates last', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withSort(sort: SpeakSort.oldest),
      );

      expect(listing.titles.take(6), [
        'Anders',
        'Sarah',
        'Louise',
        'John',
        'Opening speak',
        'Sigi',
      ]);
      expect(listing.titles.skip(8).take(2), ['Mette', 'Main speak']);
    });

    test('Name sort folds Danish letters', () {
      final catalog = [
        sampleSpeak(
          slug: const SpeakSlug('a'),
          name: const FeedText('Åse'),
          location: const FeedText('KOKNA 1'),
          year: const FeedText('2020'),
        ),
        sampleSpeak(
          slug: const SpeakSlug('b'),
          name: const FeedText('Bo'),
          location: const FeedText('KOKNA 1'),
          year: const FeedText('2021'),
        ),
        sampleSpeak(
          slug: const SpeakSlug('c'),
          name: const FeedText('Anders'),
          location: const FeedText('KOKNA 1'),
          year: const FeedText('2019'),
        ),
      ].catalog;

      final listing = catalog.listed(
        selection: SpeakSelection.initial.withSort(sort: SpeakSort.name),
      );

      expect(listing.titles, ['Anders', 'Åse', 'Bo']);
    });

    test('All terms must match', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withQuery(
          query: const SearchInput(' KOKNA  2026 '),
        ),
        typed: const SearchInput('kokna 2026'),
      );

      expect(listing.titles, ['John', 'Opening speak', 'Sigi']);
      expect(listing.inUse, FiltersInUse.yes);
      expect(listing.activeFilters, const FilterCount(0));
    });

    test('Language words are searchable', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withQuery(
          query: const SearchInput('engelsk'),
        ),
      );

      expect(listing.titles, ['John', 'Sarah', 'Mike']);
    });

    test('Kind words in both languages are searchable', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withQuery(
          query: const SearchInput('hovedspeak'),
        ),
      );

      expect(listing.titles, ['John', 'Sigi', 'Main speak']);
    });

    test('Convention chip filters the list', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withConventions(
          conventions: {const ConventionKey('kokna')},
        ),
      );

      expect(listing.sectionNames, ['KOKNA · København']);
      expect(listing.activeFilters, const FilterCount(1));
    });

    test('a convention missing after a reload is ignored', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withConventions(
          conventions: {const ConventionKey('gone')},
        ),
      );

      expect(listing.matchCount, const SpeakCount(12));
      expect(listing.activeFilters, const FilterCount(0));
    });

    test('Year options follow other filters', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withLanguages(
          languages: {SpeakLanguage.english},
        ),
      );

      expect(listing.yearOptions, const [
        SpeakYear(2026),
        SpeakYear(2024),
        SpeakYear(2022),
      ]);
    });

    test('a chosen year without speaks stays an option', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial
            .withLanguages(languages: {SpeakLanguage.english})
            .withYears(years: {const SpeakYear(1998)}),
      );

      expect(listing.yearOptions.first, const SpeakYear(2026));
      expect(listing.yearOptions.last, const SpeakYear(1998));
      expect(listing.matchCount, const SpeakCount(0));
      expect(listing.activeFilters, const FilterCount(2));
    });

    test('years filter by the speak year', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withYears(
          years: {const SpeakYear(2022)},
        ),
      );

      expect(listing.titles, ['Mette', 'Mike']);
    });

    test('only started keeps the started speaks', () {
      final listing = sampleSpeakCatalog().listed(
        selection: SpeakSelection.initial.withOnlyStarted(
          onlyStarted: OnlyStarted.on,
        ),
        started: {speakId(_anders), speakId(_mette)},
      );

      expect(listing.titles, ['Anders', 'Mette']);
      expect(listing.activeFilters, const FilterCount(1));
    });

    test('the first page holds 40 speaks and offers more', () {
      final listing = manySpeaks().catalog.listed();

      expect(listing.sections.single.speaks, hasLength(40));
      expect(listing.more, MoreSpeaks.available);
    });

    test('Second page', () {
      final listing = manySpeaks().catalog.listed(
        shown: const ShownCount(80),
      );

      expect(listing.sections.single.speaks, hasLength(80));
    });

    test('the last page holds the rest and offers no more', () {
      final listing = manySpeaks().catalog.listed(
        shown: const ShownCount(120),
      );

      expect(listing.sections.single.speaks, hasLength(100));
      expect(listing.more, MoreSpeaks.none);
    });

    test('listings compare by value', () {
      final listing = sampleSpeakCatalog().listed();

      expect(listing, sampleSpeakCatalog().listed());
      expect(listing.hashCode, sampleSpeakCatalog().listed().hashCode);
      expect(listing.toString(), contains('12'));
      expect(listing.sections.first.toString(), contains('kokna'));
    });
  });

  group('SpeakResumes', () {
    test('Most recent first, capped at ten', () {
      final catalog = manySpeaks(count: const RowCount(12)).catalog;
      final index = [
        for (final index in List.generate(12, (index) => index))
          (
            SpeakSlug('many-$index'),
            aSpeakPoint(
              slug: SpeakSlug('many-$index'),
              updatedAt: Instant(DateTime.utc(2026, 1, index + 1)),
            ),
          ),
      ].index;

      final resumes = SpeakResumes.of(
        catalog: catalog,
        index: index,
        active: const NoActiveSpeak(),
      );

      expect(resumes.continueList, hasLength(10));
      expect(resumes.continueList.first.id, const SpeakSlug('many-11').url.id);
      expect(resumes.startedCount, const SpeakCount(12));
    });

    test('the active speak comes first and counts as started', () {
      final index = [(_anders, aSpeakPoint())].index;

      final resumes = SpeakResumes.of(
        catalog: sampleSpeakCatalog(),
        index: index,
        active: ActiveSpeakOf(id: speakId(_sigi)),
      );

      expect(resumes.continueList.map((speak) => speak.id), [
        speakId(_sigi),
        speakId(_anders),
      ]);
      expect(resumes.started, {speakId(_sigi), speakId(_anders)});
    });

    test('short, finished and unknown points are left out', () {
      final index = [
        (_anders, aSpeakPoint(position: const Duration(seconds: 4))),
        (
          _louise,
          aSpeakPoint(slug: _louise, position: const Duration(minutes: 10)),
        ),
        (const SpeakSlug('unknown'), aSpeakPoint()),
      ].index;

      final resumes = SpeakResumes.of(
        catalog: sampleSpeakCatalog(),
        index: index,
        active: ActiveSpeakOf(id: const SpeakSlug('unknown').url.id),
      );

      expect(resumes, SpeakResumes.none);
      expect(resumes.hashCode, SpeakResumes.none.hashCode);
    });

    test('a book playlist is not an active speak', () {
      expect(
        ActiveSpeak.of(
          player: PlayerActive(
            playlist: aBookPlaylist(),
            trackIndex: const TrackIndex(0),
            status: ActiveStatus.playing,
            position: Duration.zero,
            length: const UnknownLength(),
          ),
        ),
        const NoActiveSpeak(),
      );
    });

    test('an idle player has no active speak', () {
      expect(
        ActiveSpeak.of(player: const PlayerIdle()),
        const NoActiveSpeak(),
      );
    });

    test('active speaks hash by value', () {
      expect(
        const ActiveSpeakOf(id: aSpeakUrl).hashCode,
        const ActiveSpeakOf(id: aSpeakUrl).hashCode,
      );
    });
  });

  group('SpeakRowView', () {
    test('the playing speak shows live progress and a pause icon', () {
      final view = SpeakRowView.of(
        playback: SpeakPlayback.of(
          id: aSpeakUrl,
          player: ActiveStatus.playing.speakPlayer,
        ),
        saved: const NotStarted(),
      );

      expect(view.icon, SpeakIcon.pause);
      expect(view.tone, RowTone.started);
      expect(view.progress, isA<LiveProgress>());
    });

    test('a loading speak shows the loading icon', () {
      final view = SpeakRowView.of(
        playback: SpeakPlayback.of(
          id: aSpeakUrl,
          player: ActiveStatus.loading.speakPlayer,
        ),
        saved: const NotStarted(),
      );

      expect(view.icon, SpeakIcon.loading);
    });

    test('a paused speak shows the play icon', () {
      final view = SpeakRowView.of(
        playback: SpeakPlayback.of(
          id: aSpeakUrl,
          player: ActiveStatus.paused.speakPlayer,
        ),
        saved: const NotStarted(),
      );

      expect(view.icon, SpeakIcon.play);
    });

    test('other speaks are not playing', () {
      expect(
        SpeakPlayback.of(
          id: speakId(_anders),
          player: ActiveStatus.playing.speakPlayer,
        ),
        const NotPlayingSpeak(),
      );
    });

    test('other speaks show their resume point', () {
      final view = SpeakRowView.of(
        playback: const NotPlayingSpeak(),
        saved: ResumeAt(point: aSpeakPoint()),
      );

      expect(view.icon, SpeakIcon.play);
      expect(view.tone, RowTone.started);
      expect(view.progress, isA<ResumeProgress>());
      expect(view.toString(), contains('play'));
    });

    test('speaks never started show a plain row', () {
      final view = SpeakRowView.of(
        playback: const NotPlayingSpeak(),
        saved: const NotStarted(),
      );

      expect(
        view,
        const SpeakRowView(
          icon: SpeakIcon.play,
          progress: NoProgress(),
          tone: RowTone.plain,
        ),
      );
    });

    test('playbacks compare by value', () {
      final playback = SpeakPlayback.of(
        id: aSpeakUrl,
        player: ActiveStatus.playing.speakPlayer,
      );
      final same = SpeakPlayback.of(
        id: aSpeakUrl,
        player: ActiveStatus.playing.speakPlayer,
      );

      expect(playback, same);
      expect(playback.hashCode, same.hashCode);
      expect(
        const NotPlayingSpeak().hashCode,
        const NotPlayingSpeak().hashCode,
      );
    });

    test('a speak plays as one track without a known length', () {
      final speak = sampleSpeakAt(slug: _sigi);

      final playlist = speakPlaylist(
        speak: speak,
        trackTitle: english.trackTitle(speak: speak),
        cover: speakCover,
      );

      expect(playlist.id, speakId(_sigi));
      expect(playlist.kind, PlaylistKind.speak);
      expect(playlist.title, const PlaylistTitle('KOKNA - København'));
      expect(playlist.cover, speakCover);
      expect(playlist.tracks.single.id, TrackId(_sigi.url.value));
      expect(
        playlist.tracks.single.title,
        const TrackTitle('Sigi · Main speak · KOKNA 30 · 2026'),
      );
      expect(playlist.tracks.single.label.length, const UnknownLength());
    });
  });

  group('SpeakTexts', () {
    test('Meta with edition and year', () {
      final speak = sampleSpeakAt(slug: _sigi);

      expect(english.title(speak: speak).value, 'Sigi');
      expect(
        english.metaLine(speak: speak).value,
        'Main speak · KOKNA 30 · 2026',
      );
    });

    test('Edition shortened by convention label', () {
      final speak = sampleSpeakAt(slug: _ase);

      expect(
        english.contextLine(speak: speak).value,
        'Konvent-camp Skanderborg · 2015',
      );
      expect(english.metaLine(speak: speak).value, '2015');
    });

    test('English speaks say so', () {
      final speak = sampleSpeakAt(slug: _john);

      expect(
        english.metaLine(speak: speak).value,
        'Main speak · KOKNA 30 · 2026 · English',
      );
      expect(
        _danish.metaLine(speak: speak).value,
        'Hovedspeak · KOKNA 30 · 2026 · Engelsk',
      );
    });

    test('kind titles are localised', () {
      final mainOnly = sampleSpeakCatalog().speaks.firstWhere(
        (speak) => speak.title == const KindTitle(kind: SpeakKind.main),
      );

      expect(_danish.title(speak: mainOnly).value, 'Hovedspeak');
      expect(english.metaLine(speak: mainOnly).value, '');
      expect(english.contextLine(speak: mainOnly).value, 'Viborg online møder');
    });

    test('languages and kinds are localised', () {
      expect(_danish.language(language: SpeakLanguage.danish).value, 'Dansk');
      expect(english.kind(kind: SpeakKind.closing).value, 'Closing speak');
    });

    test('titles fall back to the edition and the convention', () {
      final catalog = [
        aSpeakEntryDto(
          name: const FeedText(''),
          location: const FeedText('KOKNA 30'),
          url: const SpeakSlug('edition').url,
        ),
        aSpeakEntryDto(
          name: const FeedText(''),
          location: const FeedText('?'),
          year: const FeedText('?'),
          url: const SpeakSlug('convention').url,
        ),
      ].catalog;

      expect(
        catalog.speaks.map((speak) => english.title(speak: speak).value),
        ['KOKNA 30', 'KOKNA'],
      );
    });
  });
}

const SpeakSlug _sigi = SpeakSlug('kokna-30-hovedspeak-sigi');
const SpeakSlug _anders = SpeakSlug('kokna-27-anders');
const SpeakSlug _louise = SpeakSlug('kokna-29-afslutning-louise');
const SpeakSlug _john = SpeakSlug('kokna-30-main-john');
const SpeakSlug _ase = SpeakSlug('camp-2015-ase');
const SpeakSlug _mette = SpeakSlug('viborg-mette');

final SpeakTexts _danish = SpeakTexts.of(language: Language.danish);

extension on SpeakCatalog {
  SpeakListing listed({
    SpeakSelection selection = SpeakSelection.initial,
    ShownCount shown = ShownCount.firstPage,
    SearchInput typed = const SearchInput(''),
    Set<PlaylistId> started = const {},
  }) => SpeakListing.of(
    catalog: this,
    filters: SpeakFilters(
      typed: typed,
      selection: selection,
      panel: FilterPanel.closed,
      shown: shown,
    ),
    started: started,
    texts: english,
  );
}

extension on SpeakListing {
  List<String> get titles => sections
      .expand((section) => section.speaks)
      .map((speak) => english.title(speak: speak).value)
      .toList();

  List<String> get sectionNames => sections
      .map((section) => english.section(convention: section.convention).value)
      .toList();
}

extension on List<SpeakGroupDto> {
  SpeakCatalog get catalog => SpeakCatalog.build(
    groups: feedGroupsOf(dtos: this, language: SpeakLanguage.danish),
    kindWords: testSpeakKindWords,
  );
}

extension on List<SpeakEntryDto> {
  SpeakCatalog get catalog => [aSpeakGroupDto(speaks: this)].catalog;
}

extension on List<(SpeakSlug, ResumePoint)> {
  ResumeIndex get index => fold(
    ResumeIndex.empty,
    (index, entry) => index.withPoint(id: speakId(entry.$1), point: entry.$2),
  );
}

extension on ActiveStatus {
  PlayerActive get speakPlayer => PlayerActive(
    playlist: aSpeakPlaylist(),
    trackIndex: const TrackIndex(0),
    status: this,
    position: const Duration(minutes: 2),
    length: const KnownLength(duration: Duration(minutes: 10)),
  );
}

enum _Feeds { serve, englishFails, bothFail }

final class _Fixture {
  factory _Fixture({_Feeds feeds = _Feeds.serve}) {
    final harness = speaksHarness();
    switch (feeds) {
      case _Feeds.serve:
        break;
      case _Feeds.englishFails:
        harness.speaksFeed.serve(
          language: SpeakLanguage.english,
          outcome: const Err(error: NetworkFailure(detail: 'en')),
        );
      case _Feeds.bothFail:
        harness.speaksFeed.failBoth();
    }
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  CatalogState get state => _harness.read(speaksCatalogProvider);

  SpeakCatalog get catalog => catalogOf(_harness);

  CallCount get loads => _harness.speaksFeed.loads;

  SpeakFilters get filters => _harness.read(speakFiltersProvider);

  SpeakFiltersController get controller {
    _harness.container.listen(speakFiltersProvider, (previous, next) {});
    return _harness.read(speakFiltersProvider.notifier);
  }

  void chooseFiltersAndSortByName() => controller
    ..toggleLanguage(language: SpeakLanguage.english)
    ..toggleConvention(convention: const ConventionKey('kokna'))
    ..toggleYear(year: const SpeakYear(2025))
    ..toggleOnlyStarted()
    ..sortBy(sort: SpeakSort.name);

  void openPanel() => controller.togglePanel();

  Future<CatalogState> load() => loadedCatalog(_harness);

  void open() => _harness.read(speaksCatalogProvider);

  Future<void> reload() =>
      _harness.read(speaksCatalogProvider.notifier).reload();

  Future<void> reloadWhileLoading() async {
    await reload();
    await flush();
    open();
  }

  void advance({required Duration by}) => _harness.time.advance(by: by);

  Future<void> retryWithDanishServed() {
    _harness.speaksFeed.serve(
      language: SpeakLanguage.danish,
      outcome: Ok(
        value: feedGroupsOf(
          dtos: sampleDanishSpeaks,
          language: SpeakLanguage.danish,
        ),
      ),
    );
    return reload();
  }

  FeedHold failAndHoldDanish() =>
      (_harness.speaksFeed..failBoth()).hold(language: SpeakLanguage.danish);
}
