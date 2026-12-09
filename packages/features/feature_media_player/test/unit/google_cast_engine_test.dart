@Tags(['unit'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

final class EngineRig {
  EngineRig({required this.engine, required this.receiver, required this.time})
    : events = [] {
    engine.events.listen(events.add);
  }

  final GoogleCastEngine engine;
  final GoogleCastMimic receiver;
  final TestTime time;
  final List<EngineEvent> events;

  Future<LoadToken> load({
    Duration startAt = const Duration(seconds: 300),
  }) async {
    final token = LoadToken();
    await engine.load(item: chapter(), startAt: startAt, token: token);
    await flush();
    return token;
  }

  Future<void> report({
    required ReceiverPhase phase,
    Duration position = Duration.zero,
    MediaLength length = const UnknownLength(),
  }) async {
    receiver.report(phase: phase, position: position, length: length);
    await flush();
  }

  Future<void> advance(Duration by) async {
    time.advance(by: by);
    await flush();
  }
}

EngineItem chapter() => EngineItem(
  url: AudioUrl(Uri.parse('https://audio.test/chapter-1.mp3')),
  title: const TrackTitle('Chapter 1'),
  album: const PlaylistTitle('Basis Tekst'),
  length: const KnownLength(duration: Duration(seconds: 490)),
);

EngineRig rig() {
  final time = TestTime.copenhagen(startAt: anInstant());
  final receiver = GoogleCastMimic(
    startsWith: const GoogleCastNoReceivers(),
    receiverAt: Duration.zero,
  );
  final engine = GoogleCastEngine(
    googleCast: receiver,
    ticker: FakeTicker(time: time),
  );
  addTearDown(engine.dispose);
  addTearDown(receiver.dispose);
  return EngineRig(engine: engine, receiver: receiver, time: time);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('load sends the item to the receiver', () async {
    final setup = rig();
    await setup.load();
    expect(
      setup.receiver.lastLoad,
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

  test('playing is reported once per item', () async {
    final setup = rig();
    final token = await setup.load();
    await setup.report(phase: ReceiverPhase.playing);
    await setup.report(phase: ReceiverPhase.paused);
    await setup.report(phase: ReceiverPhase.playing);
    expect(setup.events, hasLength(1));
    expect(
      setup.events.single,
      isA<EngineRunning>().having((event) => event.token, 'token', token),
    );
  });

  test('finished before playing is ignored', () async {
    final setup = rig();
    await setup.load();
    await setup.report(phase: ReceiverPhase.finished);
    await setup.report(phase: ReceiverPhase.cancelled);
    await setup.report(phase: ReceiverPhase.interrupted);
    expect(setup.events, isEmpty);
  });

  test('finished after playing ends the item', () async {
    final setup = rig();
    final token = await setup.load();
    await setup.report(phase: ReceiverPhase.playing);
    await setup.report(phase: ReceiverPhase.finished);
    expect(setup.events.last, isA<EngineEnded>());
    expect(setup.events.last.token, token);
    await setup.report(phase: ReceiverPhase.finished);
    expect(setup.events, hasLength(2));
  });

  test('a receiver error fails the item', () async {
    final setup = rig();
    await setup.load();
    await setup.report(phase: ReceiverPhase.failed);
    expect(setup.events.single, isA<EngineFailed>());
  });

  test('a failed load fails the item', () async {
    final setup = rig();
    setup.receiver.answer = GoogleCastLoadAnswer.fail;
    await setup.load();
    expect(
      setup.events.single,
      isA<EngineFailed>().having(
        (event) => event.detail,
        'detail',
        const EngineFailureDetail('Load failed: 2100'),
      ),
    );
  });

  test('a known length is reported when it changes', () async {
    final setup = rig();
    await setup.load();
    await setup.report(
      phase: ReceiverPhase.buffering,
      length: const KnownLength(duration: Duration(seconds: 491)),
    );
    await setup.report(
      phase: ReceiverPhase.buffering,
      length: const KnownLength(duration: Duration(seconds: 491)),
    );
    expect(setup.events, [
      isA<EngineLength>().having(
        (event) => event.length,
        'length',
        const Duration(seconds: 491),
      ),
    ]);
  });

  test('the position is read every second while playing only', () async {
    final setup = rig();
    final token = await setup.load();
    await setup.report(phase: ReceiverPhase.playing, position: 300.seconds);
    setup.receiver.receiverAt = 301.seconds;
    await setup.advance(1.seconds);
    setup.receiver.receiverAt = 302.seconds;
    await setup.advance(1.seconds);
    expect(
      setup.events
          .whereType<EnginePosition>()
          .where((event) => event.token == token)
          .map((event) => event.position),
      [301.seconds, 302.seconds],
    );
    await setup.report(phase: ReceiverPhase.paused, position: 302.seconds);
    await setup.advance(3.seconds);
    expect(setup.events, hasLength(3));
  });

  test('seek and pause during the load wait for the receiver', () async {
    final setup = rig();
    setup.receiver.answer = GoogleCastLoadAnswer.hold;
    final loading = setup.engine.load(
      item: chapter(),
      startAt: Duration.zero,
      token: LoadToken(),
    );
    await setup.engine.seek(position: 50.seconds);
    await setup.engine.pause();
    await setup.engine.play();
    await setup.engine.pause();
    expect(setup.receiver.seeks, isEmpty);
    expect(setup.receiver.pauses, const CallCount(0));
    setup.receiver.acceptHeld();
    await loading;
    expect(setup.receiver.seeks, [50.seconds]);
    expect(setup.receiver.pauses, const CallCount(1));
  });

  test('calls after the load go to the receiver', () async {
    final setup = rig();
    await setup.load();
    await setup.engine.play();
    await setup.engine.pause();
    await setup.engine.seek(position: -5.seconds);
    expect(setup.receiver.plays, const CallCount(1));
    expect(setup.receiver.pauses, const CallCount(1));
    expect(setup.receiver.seeks, [Duration.zero]);
  });

  test('release pauses the receiver and ignores later calls', () async {
    final setup = rig();
    await setup.load();
    await setup.engine.release();
    expect(setup.receiver.pauses, const CallCount(1));
    await setup.engine.play();
    await setup.engine.pause();
    await setup.engine.seek(position: 5.seconds);
    await setup.report(phase: ReceiverPhase.playing);
    expect(setup.receiver.plays, const CallCount(0));
    expect(setup.receiver.pauses, const CallCount(1));
    expect(setup.events, isEmpty);
  });

  test('a load released before the receiver answers is dropped', () async {
    final setup = rig();
    setup.receiver.answer = GoogleCastLoadAnswer.hold;
    final loading = setup.engine.load(
      item: chapter(),
      startAt: Duration.zero,
      token: LoadToken(),
    );
    await setup.engine.release();
    setup.receiver.acceptHeld();
    await loading;
    await setup.report(phase: ReceiverPhase.playing);
    expect(setup.events, isEmpty);
    expect(setup.receiver.pauses, const CallCount(0));
  });
}
