@Tags(['unit'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  group('loading', () {
    test('load sends the item to the receiver', () async {
      final fixture = _Fixture();

      await fixture.load();

      expect(
        fixture.lastLoad,
        GoogleCastMedia(
          url: AudioUrl(Uri.parse('https://audio.test/chapter-1.mp3')),
          contentType: GoogleCastContentType.mpeg,
          title: const TrackTitle('Chapter 1'),
          album: const PlaylistTitle('Basis Tekst'),
          length: const KnownLength(duration: Duration(seconds: 490)),
          position: const Duration(seconds: 300),
        ),
      );
    });

    test('a failed load fails the item', () async {
      final fixture = _Fixture(answer: GoogleCastLoadAnswer.fail);

      await fixture.load();

      expect(
        fixture.events.single,
        isA<EngineFailed>().having(
          (event) => event.detail,
          'detail',
          const EngineFailureDetail('Load failed: 2100'),
        ),
      );
    });
  });

  group('receiver phases', () {
    test('playing is reported once per item', () async {
      final fixture = _Fixture();
      final token = await fixture.load();

      await fixture.report(phase: ReceiverPhase.playing);
      await fixture.report(phase: ReceiverPhase.paused);
      await fixture.report(phase: ReceiverPhase.playing);

      expect(fixture.events, hasLength(1));
      expect(
        fixture.events.single,
        isA<EngineRunning>().having((event) => event.token, 'token', token),
      );
    });

    test('finished before playing is ignored', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.report(phase: ReceiverPhase.finished);
      await fixture.report(phase: ReceiverPhase.cancelled);
      await fixture.report(phase: ReceiverPhase.interrupted);

      expect(fixture.events, isEmpty);
    });

    test('finished after playing ends the item', () async {
      final fixture = _Fixture();
      final token = await fixture.load();

      await fixture.report(phase: ReceiverPhase.playing);
      await fixture.report(phase: ReceiverPhase.finished);

      expect(fixture.events.last, isA<EngineEnded>());
      expect(fixture.events.last.token, token);
    });

    test('a second finished is ignored', () async {
      final fixture = _Fixture();
      await fixture.load();
      await fixture.report(phase: ReceiverPhase.playing);
      await fixture.report(phase: ReceiverPhase.finished);

      await fixture.report(phase: ReceiverPhase.finished);

      expect(fixture.events, hasLength(2));
    });

    test('a receiver error fails the item', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.report(phase: ReceiverPhase.failed);

      expect(fixture.events.single, isA<EngineFailed>());
    });

    test('a known length is reported when it changes', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.report(
        phase: ReceiverPhase.buffering,
        length: const KnownLength(duration: Duration(seconds: 491)),
      );
      await fixture.report(
        phase: ReceiverPhase.buffering,
        length: const KnownLength(duration: Duration(seconds: 491)),
      );

      expect(fixture.events, [
        isA<EngineLength>().having(
          (event) => event.length,
          'length',
          const Duration(seconds: 491),
        ),
      ]);
    });
  });

  group('position', () {
    test('the position is read every second while playing', () async {
      final fixture = _Fixture();
      final token = await fixture.load();
      await fixture.report(phase: ReceiverPhase.playing, position: 300.seconds);

      await fixture.tickWithReceiverAt(position: 301.seconds);
      await fixture.tickWithReceiverAt(position: 302.seconds);

      expect(
        fixture.events
            .whereType<EnginePosition>()
            .where((event) => event.token == token)
            .map((event) => event.position),
        [301.seconds, 302.seconds],
      );
    });

    test('the position is not read while paused', () async {
      final fixture = _Fixture();
      await fixture.load();
      await fixture.report(phase: ReceiverPhase.playing, position: 300.seconds);
      await fixture.tickWithReceiverAt(position: 301.seconds);
      await fixture.tickWithReceiverAt(position: 302.seconds);

      await fixture.report(phase: ReceiverPhase.paused, position: 302.seconds);
      await fixture.advance(by: 3.seconds);

      expect(fixture.events, hasLength(3));
    });
  });

  group('controls during the load', () {
    test('seek and pause wait for the receiver', () async {
      final fixture = _Fixture(answer: GoogleCastLoadAnswer.hold);
      fixture.startLoad().ignore();

      await fixture.seek(position: 50.seconds);
      await fixture.pause();
      await fixture.play();
      await fixture.pause();

      expect(fixture.seeks, isEmpty);
      expect(fixture.pauses, const CallCount(0));
    });

    test('seek and pause reach the receiver once it answers', () async {
      final fixture = _Fixture(answer: GoogleCastLoadAnswer.hold);
      final loading = fixture.startLoad();
      await fixture.seek(position: 50.seconds);
      await fixture.pause();
      await fixture.play();
      await fixture.pause();

      await fixture.acceptHeld(loading: loading);

      expect(fixture.seeks, [50.seconds]);
      expect(fixture.pauses, const CallCount(1));
    });
  });

  group('controls after the load', () {
    test('calls after the load go to the receiver', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.play();
      await fixture.pause();
      await fixture.seek(position: -5.seconds);

      expect(fixture.plays, const CallCount(1));
      expect(fixture.pauses, const CallCount(1));
      expect(fixture.seeks, [Duration.zero]);
    });
  });

  group('release', () {
    test('release pauses the receiver', () async {
      final fixture = _Fixture();
      await fixture.load();

      await fixture.release();

      expect(fixture.pauses, const CallCount(1));
    });

    test('release ignores later calls', () async {
      final fixture = _Fixture();
      await fixture.load();
      await fixture.release();

      await fixture.play();
      await fixture.pause();
      await fixture.seek(position: 5.seconds);
      await fixture.report(phase: ReceiverPhase.playing);

      expect(fixture.plays, const CallCount(0));
      expect(fixture.pauses, const CallCount(1));
      expect(fixture.events, isEmpty);
    });

    test('a load released before the receiver answers is dropped', () async {
      final fixture = _Fixture(answer: GoogleCastLoadAnswer.hold);
      final loading = fixture.startLoad();

      await fixture.release();
      await fixture.acceptHeld(loading: loading);
      await fixture.report(phase: ReceiverPhase.playing);

      expect(fixture.events, isEmpty);
      expect(fixture.pauses, const CallCount(0));
    });
  });
}

final class _Fixture {
  factory _Fixture({
    GoogleCastLoadAnswer answer = GoogleCastLoadAnswer.accept,
  }) {
    TestWidgetsFlutterBinding.ensureInitialized();
    final time = TestTime.copenhagen(startAt: anInstant());
    final receiver = GoogleCastMimic(
      startsWith: const GoogleCastNoReceivers(),
      receiverAt: Duration.zero,
    )..answer = answer;
    final engine = GoogleCastEngine(
      googleCast: receiver,
      ticker: FakeTicker(time: time),
    );
    addTearDown(engine.dispose);
    addTearDown(receiver.dispose);
    final events = <EngineEvent>[];
    engine.events.listen(events.add);
    return _Fixture._(
      engine: engine,
      receiver: receiver,
      time: time,
      events: events,
    );
  }

  const _Fixture._({
    required GoogleCastEngine engine,
    required GoogleCastMimic receiver,
    required TestTime time,
    required this.events,
  }) : _engine = engine,
       _receiver = receiver,
       _time = time;

  static final EngineItem _chapter = EngineItem(
    url: AudioUrl(Uri.parse('https://audio.test/chapter-1.mp3')),
    title: const TrackTitle('Chapter 1'),
    album: const PlaylistTitle('Basis Tekst'),
    length: const KnownLength(duration: Duration(seconds: 490)),
  );

  final GoogleCastEngine _engine;
  final GoogleCastMimic _receiver;
  final TestTime _time;
  final List<EngineEvent> events;

  GoogleCastMedia get lastLoad => _receiver.lastLoad;

  List<Duration> get seeks => _receiver.seeks;

  CallCount get plays => _receiver.plays;

  CallCount get pauses => _receiver.pauses;

  Future<LoadToken> load() async {
    final token = LoadToken();
    await _engine.load(
      item: _chapter,
      startAt: const Duration(seconds: 300),
      token: token,
    );
    await flush();
    return token;
  }

  Future<void> startLoad() =>
      _engine.load(item: _chapter, startAt: Duration.zero, token: LoadToken());

  Future<void> acceptHeld({required Future<void> loading}) async {
    _receiver.acceptHeld();
    await loading;
  }

  Future<void> report({
    required ReceiverPhase phase,
    Duration position = Duration.zero,
    MediaLength length = const UnknownLength(),
  }) async {
    _receiver.report(phase: phase, position: position, length: length);
    await flush();
  }

  Future<void> tickWithReceiverAt({required Duration position}) async {
    _receiver.receiverAt = position;
    await advance(by: 1.seconds);
  }

  Future<void> advance({required Duration by}) async {
    _time.advance(by: by);
    await flush();
  }

  Future<void> play() => _engine.play();

  Future<void> pause() => _engine.pause();

  Future<void> seek({required Duration position}) =>
      _engine.seek(position: position);

  Future<void> release() => _engine.release();
}
