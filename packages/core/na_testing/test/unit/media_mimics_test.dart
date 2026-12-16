@Tags(['unit'])
library;

import 'dart:async';

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('AudioEngineMimic playing', () {
    test('like just_audio it reports the length while loading', () {
      final fixture = _Fixture(length: KnownLength(duration: 3.seconds));

      unawaited(fixture.load(startAt: 1.seconds));

      expect(
        fixture.events.single,
        isA<EngineLength>()
            .having((event) => event.token, 'token', fixture.token)
            .having((event) => event.length, 'length', 3.seconds),
      );
    });

    test('a played item runs and ticks with the load token', () async {
      final fixture = _Fixture(length: KnownLength(duration: 3.seconds));
      await fixture.load(startAt: 1.seconds);

      await fixture.engine.play();
      fixture.time.advance(by: 1.seconds);

      expect(fixture.events.map((event) => event.runtimeType), [
        EngineLength,
        EngineRunning,
        EnginePosition,
      ]);
      expect(
        fixture.events.every((event) => event.token == fixture.token),
        isTrue,
      );
      expect(fixture.engine.position, 2.seconds);
    });

    test('a played item ends at its length', () async {
      final fixture = _Fixture(length: KnownLength(duration: 3.seconds));
      await fixture.load(startAt: 1.seconds);

      await fixture.engine.play();
      fixture.time
        ..advance(by: 1.seconds)
        ..advance(by: 1.seconds);

      expect(fixture.events.last, isA<EngineEnded>());
    });

    test('records where a load starts', () async {
      final fixture = _Fixture();

      await fixture.load(startAt: 1.seconds);

      expect(fixture.engine.loads.single.startAt, 1.seconds);
    });
  });

  group('AudioEngineMimic on cue', () {
    test('an item on cue does not run when played', () async {
      final fixture = _Fixture(start: EngineStart.onCue);
      await fixture.load();

      await fixture.engine.play();
      fixture.time.advance(by: 5.seconds);

      expect(fixture.events, isEmpty);
    });

    test('an item on cue runs once it is run', () async {
      final fixture = _Fixture(start: EngineStart.onCue);
      await fixture.load();
      await fixture.engine.play();
      fixture.time.advance(by: 5.seconds);

      fixture.engine.run();

      expect(fixture.events.single, isA<EngineRunning>());
    });
  });

  group('AudioEngineMimic controls', () {
    test('a paused engine reports no positions', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.engine.play();
      await fixture.engine.pause();
      fixture.time.advance(by: 3.seconds);

      expect(fixture.events.whereType<EnginePosition>(), isEmpty);
    });

    test('records plays, pauses, seeks and releases', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.engine.play();
      await fixture.engine.pause();
      await fixture.engine.play();
      await fixture.engine.seek(position: 30.seconds);
      await fixture.engine.release();

      expect(fixture.engine.seeks, [30.seconds]);
      expect(fixture.engine.pauses, const CallCount(1));
      expect(fixture.engine.plays, const CallCount(2));
      expect(fixture.engine.releases, const CallCount(1));
      expect(fixture.engine.playback, EnginePlayback.stopped);
    });

    test('a failure is reported with its detail', () async {
      final fixture = _Fixture();
      await fixture.load();

      fixture.engine
        ..fail(detail: const EngineFailureDetail('404'))
        ..emit(event: EngineEnded(token: fixture.engine.token));

      expect(
        fixture.events.whereType<EngineFailed>().single.detail.text,
        '404',
      );
      expect(fixture.events.last, isA<EngineEnded>());
    });

    test('a load compares by value and prints its item', () async {
      final fixture = _Fixture();

      await fixture.load();

      final load = fixture.engine.loads.single;
      expect(
        load,
        EngineLoad(
          item: _item,
          startAt: Duration.zero,
          token: fixture.engine.token,
        ),
      );
      expect(load.toString(), contains('a.mp3'));
      expect(load.hashCode, isNot(0));
    });
  });

  group('MediaSessionMimic', () {
    test('records the shown track and every playback', () async {
      final fixture = _Fixture();

      await fixture.session.show(track: _track, playback: _playing);
      await fixture.session.update(playback: _playing);

      expect(fixture.session.lastTrack, _track);
      expect(fixture.session.lastPlayback, _playing);
      expect(fixture.session.playbacks, hasLength(2));
    });

    test('forwards pressed commands', () {
      final fixture = _Fixture();

      fixture.session.press(command: const RemotePause());

      expect(fixture.commands.single, isA<RemotePause>());
    });

    test('records hiding', () async {
      final fixture = _Fixture();
      await fixture.session.show(track: _track, playback: _playing);

      await fixture.session.hide();

      expect(fixture.session.visibility, SessionVisibility.hidden);
      expect(fixture.session.hides, const CallCount(1));
    });
  });

  group('AudiobooksMimic', () {
    test('synthetic books load', () async {
      final books = AudiobooksMimic.synthetic();

      final loaded = await books.load(book: AudiobookId.howAndWhy);

      expect(
        loaded,
        Ok<Audiobook, Failure>(value: anAudiobook(id: AudiobookId.howAndWhy)),
      );
    });

    test('a served outcome replaces a book', () async {
      final books = AudiobooksMimic.synthetic()
        ..serve(
          book: AudiobookId.howAndWhy,
          outcome: const Err(error: UnavailableFailure(what: 'x')),
        );

      final loaded = await books.load(book: AudiobookId.howAndWhy);

      expect(loaded, isA<Err<Audiobook, Failure>>());
    });

    test('a missing book fails', () async {
      final books = AudiobooksMimic(books: const {});

      final loaded = await books.load(book: AudiobookId.basicText);

      expect(loaded, isA<Err<Audiobook, Failure>>());
    });

    test('counts loads', () async {
      final books = AudiobooksMimic.synthetic();

      await books.load(book: AudiobookId.howAndWhy);
      await books.load(book: AudiobookId.howAndWhy);
      await books.load(book: AudiobookId.basicText);

      expect(books.loads, const CallCount(3));
    });
  });

  group('readings', () {
    test('synthetic readings load two readings', () async {
      final readings = await ReadingsMimic.synthetic().load();

      expect(
        readings,
        isA<Ok<ReadingCollection, Failure>>().having(
          (ok) => ok.value.readings.length,
          'readings',
          2,
        ),
      );
    });

    test('the collection builder takes its readings', () {
      expect(
        aReadingCollection(readings: [aReading()]).readings.single.title,
        const ReadingTitle('Hvem er en addict?'),
      );
    });
  });

  group('media builders', () {
    test('a book playlist has five tracks', () {
      expect(aBookPlaylist().tracks, hasLength(5));
    });

    test('a speak playlist is the speak url', () {
      expect(aSpeakPlaylist().id, aSpeakUrl);
      expect(aSpeakPlaylist().tracks.single.id.value, aSpeakUrl.value);
    });

    test('a media track carries its duration label', () {
      expect(aMediaTrack().label, const DurationLabel('8:10'));
    });

    test('a stored resume point keeps the point and the index', () {
      final stored = aStoredResumePoint(point: aResumePoint());

      expect(stored.keys, [
        'mediaResume.book.basic-text',
        'mediaResume.index.book',
      ]);
    });

    test('a legacy resume dump holds the basic text by default', () {
      expect(
        aLegacyResumeDump().mediaResume?.keys,
        ['mediaResume.book.basic-text'],
      );
    });

    test('a legacy resume dump takes its entries', () {
      expect(
        aLegacyResumeDump(
          entries: const {'mediaResume.book.x': ResumePointDto()},
        ).mediaResume?.keys,
        ['mediaResume.book.x'],
      );
    });
  });
}

final EngineItem _item = EngineItem(
  url: AudioUrl(Uri.parse('https://audio.test/a.mp3')),
  title: const TrackTitle('A'),
  album: const PlaylistTitle('Book'),
  length: const UnknownLength(),
);

const SessionTrack _track = SessionTrack(
  id: TrackId('a'),
  title: TrackTitle('A'),
  album: PlaylistTitle('B'),
  cover: NoCover(),
  length: UnknownLength(),
  kind: PlaylistKind.speak,
  previous: Neighbour.unavailable,
  next: Neighbour.unavailable,
);

const SessionPlayback _playing = SessionPlayback(
  status: ActiveStatus.playing,
  position: Duration.zero,
);

final class _Fixture {
  factory _Fixture({
    EngineStart start = EngineStart.whenPlayed,
    MediaLength length = const UnknownLength(),
  }) {
    final time = TestTime.copenhagen(startAt: anInstant());
    final engine = AudioEngineMimic(
      time: time,
      start: start,
      reportedLength: length,
    );
    addTearDown(engine.dispose);
    final session = MediaSessionMimic();
    addTearDown(session.dispose);
    final fixture = _Fixture._(time: time, engine: engine, session: session);
    engine.events.listen(fixture.events.add);
    session.commands.listen(fixture.commands.add);
    return fixture;
  }

  _Fixture._({
    required this.time,
    required this.engine,
    required this.session,
  });

  final TestTime time;
  final AudioEngineMimic engine;
  final MediaSessionMimic session;
  final LoadToken token = LoadToken();
  final List<EngineEvent> events = [];
  final List<RemoteCommand> commands = [];

  Future<void> load({Duration startAt = Duration.zero}) =>
      engine.load(item: _item, startAt: startAt, token: token);
}
