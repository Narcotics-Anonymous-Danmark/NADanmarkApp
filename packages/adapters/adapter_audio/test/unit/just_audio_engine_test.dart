@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_audio/adapter_audio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' hide PlayerState;
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

import '../support/just_audio_platform_mimic.dart';

void main() {
  group('loading', () {
    test('starts at the given position', () async {
      final fixture = _Fixture();

      await fixture.load(startAt: 120.s);

      expect(fixture.player.loads.single.initialPosition, 120.s);
    });

    test('reports the length with the caller token', () async {
      final fixture = _Fixture();

      unawaited(fixture.load());
      await fixture.settle();

      expect(
        fixture.events.whereType<EngineLength>().single,
        isA<EngineLength>()
            .having((event) => event.token, 'token', fixture.token)
            .having((event) => event.length, 'length', 300.s),
      );
    });

    test('does not run before playing', () async {
      final fixture = _Fixture();

      await fixture.load();

      expect(fixture.events.whereType<EngineRunning>(), isEmpty);
    });
  });

  group('playing', () {
    test('runs once', () async {
      final fixture = _Fixture();

      await fixture.start();

      expect(fixture.events.whereType<EngineRunning>(), hasLength(1));
    });

    test('reports the length', () async {
      final fixture = _Fixture();

      await fixture.start();

      expect(fixture.events.whereType<EngineLength>().first.length, 300.s);
    });

    test('reports positions', () async {
      final fixture = _Fixture();

      await fixture.start();

      expect(fixture.events.whereType<EnginePosition>(), isNotEmpty);
    });

    test('every event carries the token', () async {
      final fixture = _Fixture();

      await fixture.start();

      expect(
        fixture.events.every((event) => event.token == fixture.token),
        isTrue,
      );
    });

    test('seeks to the given position', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.seekPauseAndResume();

      expect(fixture.player.seeks, contains(200.s));
    });

    test('pauses', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.seekPauseAndResume();

      expect(fixture.player.pauses, const CallCount(1));
    });

    test('resuming does not run again', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.seekPauseAndResume();

      expect(fixture.events.whereType<EngineRunning>(), hasLength(1));
    });

    test('completion ends the item', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.complete();

      expect(fixture.events.last, isA<EngineEnded>());
    });
  });

  group('failures', () {
    test('a refused load fails with its token', () async {
      final fixture = _Fixture();
      await fixture.load();
      final refused = LoadToken();

      await fixture.loadRefused(token: refused);
      await fixture.settle();

      expect(
        fixture.events.whereType<EngineFailed>().single,
        isA<EngineFailed>()
            .having((failed) => failed.token, 'token', refused)
            .having((failed) => failed.detail.text, 'detail', contains('404')),
      );
    });

    test('a refused load does not play', () async {
      final fixture = _Fixture();
      await fixture.load();
      await fixture.loadRefused(token: LoadToken());

      await fixture.engine.play();

      expect(fixture.player.plays, const CallCount(0));
    });

    test('a playback error fails the item', () async {
      final fixture = _Fixture();
      await fixture.start();

      await fixture.failPlayback();

      expect(
        fixture.events.whereType<EngineFailed>().single.detail.text,
        '7: source error',
      );
    });
  });

  group('release', () {
    test('a released item reports nothing more', () async {
      final fixture = _Fixture();
      await fixture.start();
      await fixture.engine.release();
      final before = fixture.events.length;

      await fixture.complete();

      expect(fixture.events.skip(before).whereType<EngineEnded>(), isEmpty);
    });
  });

  group('overrides', () {
    test('bind both ports', () {
      final fixture = _Fixture();

      final overrides = audioOverrides(
        engine: fixture.engine,
        session: AudioServiceSession(
          artwork: ArtworkFiles(
            bundle: rootBundle,
            directory: () async => throw UnimplementedError(),
          ),
        ),
      );

      expect(overrides, hasLength(2));
    });

    test('the service skips 15 s back and 30 s forward', () {
      expect(naAudioServiceConfig.rewindInterval, 15.s);
      expect(naAudioServiceConfig.fastForwardInterval, 30.s);
    });
  });
}

extension on int {
  Duration get s => Duration(seconds: this);
}

final class _Fixture {
  factory _Fixture() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final platform = JustAudioPlatformMimic();
    JustAudioPlatform.instance = platform;
    final engine = JustAudioEngine(
      player: AudioPlayer(
        handleInterruptions: false,
        handleAudioSessionActivation: false,
        androidApplyAudioAttributes: false,
      ),
      positionEvery: const Duration(milliseconds: 20),
    );
    final events = <EngineEvent>[];
    engine.events.listen(events.add);
    addTearDown(engine.dispose);
    return _Fixture._(platform: platform, engine: engine, events: events);
  }

  _Fixture._({
    required JustAudioPlatformMimic platform,
    required this.engine,
    required this.events,
  }) : _platform = platform;

  static final EngineItem _item = EngineItem(
    url: AudioUrl(Uri.parse('https://audio.test/chapter-1.mp3')),
    title: const TrackTitle('Chapter 1'),
    album: const PlaylistTitle('Book'),
    length: const UnknownLength(),
  );

  final JustAudioPlatformMimic _platform;
  final JustAudioEngine engine;
  final List<EngineEvent> events;
  final LoadToken token = LoadToken();

  JustAudioPlayerMimic get player => _platform.player;

  Future<void> load({Duration startAt = Duration.zero}) =>
      engine.load(item: _item, startAt: startAt, token: token);

  Future<void> loadRefused({required LoadToken token}) {
    _platform.answer = LoadAnswer.refuse;
    return engine.load(item: _item, startAt: Duration.zero, token: token);
  }

  Future<void> start() async {
    await load();
    await engine.play();
    await settle();
  }

  Future<void> seekPauseAndResume() async {
    await engine.seek(position: 200.s);
    await engine.pause();
    await engine.play();
    await settle();
  }

  Future<void> complete() async {
    player.emit(state: ProcessingStateMessage.completed, position: 300.s);
    await settle();
  }

  Future<void> failPlayback() async {
    player.emitError(
      code: const PlaybackErrorCode(7),
      message: const PlaybackErrorMessage('source error'),
    );
    await settle();
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 80));
}
