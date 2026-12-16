@Tags(['unit'])
library;

import 'dart:io';

import 'package:adapter_audio/adapter_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('show', () {
    test('publishes the title and the album', () async {
      final fixture = _Fixture();

      await fixture.showPlaying();

      expect(fixture.item.title, '01. Vores Symbol');
      expect(fixture.item.album, 'Basis Tekst');
    });

    test('publishes a known duration', () async {
      final fixture = _Fixture();

      await fixture.showPlaying();

      expect(fixture.item.duration, const Duration(seconds: 490));
    });

    test('publishes the cover as a copied file', () async {
      final fixture = _Fixture();

      await fixture.showPlaying(cover: _basicTextCover);

      expect(fixture.item.artUri, fixture.copiedCover);
      expect(File.fromUri(fixture.copiedCover).existsSync(), isTrue);
    });

    test('publishes the controls of a playing track', () async {
      final fixture = _Fixture();

      await fixture.showPlaying();

      expect(fixture.state.controls, [
        MediaControl.rewind,
        MediaControl.pause,
        MediaControl.fastForward,
        MediaControl.skipToNext,
        MediaControl.stop,
      ]);
      expect(fixture.state.androidCompactActionIndices, [0, 1, 2]);
    });

    test('publishes the playing state and position', () async {
      final fixture = _Fixture();

      await fixture.showPlaying();

      expect(fixture.state.playing, isTrue);
      expect(fixture.state.updatePosition, const Duration(seconds: 12));
      expect(fixture.state.processingState, AudioProcessingState.ready);
    });

    test('an unknown length has no duration', () async {
      final fixture = _Fixture();

      await fixture.showPlaying(length: const UnknownLength());

      expect(fixture.item.duration, isNull);
    });

    test('no cover has no artwork', () async {
      final fixture = _Fixture();

      await fixture.showPlaying();

      expect(fixture.item.artUri, isNull);
    });
  });

  group('update', () {
    test('without a shown track publishes no track', () async {
      final fixture = _Fixture();

      await fixture.session.update(playback: _playing);

      expect(fixture.session.mediaItem.value, isNull);
    });

    test('pausing offers play and the previous track', () async {
      final fixture = _Fixture();
      await fixture.showPlaying(previous: Neighbour.available);

      await fixture.pause();

      expect(fixture.state.controls[2], MediaControl.play);
      expect(fixture.state.controls.first, MediaControl.skipToPrevious);
      expect(fixture.state.androidCompactActionIndices, [1, 2, 3]);
      expect(fixture.state.playing, isFalse);
    });
  });

  group('hide', () {
    test('clears the session', () async {
      final fixture = _Fixture();
      await fixture.showPlaying();

      await fixture.session.hide();

      expect(fixture.session.mediaItem.value, isNull);
      expect(fixture.state.processingState, AudioProcessingState.idle);
    });
  });

  group('stateOf', () {
    test('a loading track shows as loading', () {
      final state = AudioServiceSession.stateOf(
        track: _Fixture.track(),
        playback: const SessionPlayback(
          status: ActiveStatus.loading,
          position: Duration.zero,
        ),
      );

      expect(state.processingState, AudioProcessingState.loading);
    });
  });

  group('remote buttons', () {
    test('become commands', () async {
      final fixture = _Fixture();

      await fixture.pressEveryButton();

      expect(fixture.commands.map((command) => command.runtimeType), [
        RemotePlay,
        RemotePause,
        RemoteNext,
        RemotePrevious,
        RemoteSkipForward,
        RemoteSkipBackward,
        RemoteSeek,
        RemoteToggle,
        RemoteNext,
        RemotePrevious,
        RemoteStop,
      ]);
    });

    test('seeking carries the position', () async {
      final fixture = _Fixture();

      await fixture.pressEveryButton();

      expect(
        fixture.commands.whereType<RemoteSeek>().single.position,
        const Duration(seconds: 61),
      );
    });
  });

  group('ArtworkFiles', () {
    test('a copied cover is reused', () async {
      final fixture = _Fixture();
      final first = await fixture.artwork.uriFor(cover: _basicTextCover);

      File.fromUri(fixture.copiedCover).deleteSync();

      expect(await fixture.artwork.uriFor(cover: _basicTextCover), first);
    });

    test('no cover gives no artwork', () async {
      final fixture = _Fixture();

      expect(await fixture.artwork.uriFor(cover: const NoCover()), isNull);
    });

    test('a missing asset gives no artwork', () async {
      final fixture = _Fixture.inDeniedFolder();

      final uri = await fixture.artwork.uriFor(
        cover: const BundledCover(asset: AssetKey('packages/x/missing.png')),
      );

      expect(uri, isNull);
    });

    test('a missing folder gives no artwork', () async {
      final fixture = _Fixture.inDeniedFolder();

      expect(await fixture.artwork.uriFor(cover: _basicTextCover), isNull);
    });
  });
}

const BundledCover _basicTextCover = BundledCover(
  asset: AssetKey('packages/feature_audiobooks/assets/covers/basic-text.png'),
);

const SessionPlayback _playing = SessionPlayback(
  status: ActiveStatus.playing,
  position: Duration(seconds: 12),
);

final class _Fixture {
  factory _Fixture() {
    final directory = Directory.systemTemp.createTempSync('na_artwork');
    addTearDown(() => directory.deleteSync(recursive: true));
    return _Fixture._in(directory: directory);
  }

  factory _Fixture.inDeniedFolder() =>
      _Fixture._in(directory: Directory('/proc/na-artwork-denied'));

  factory _Fixture._in({required Directory directory}) {
    final artwork = ArtworkFiles(
      bundle: RepoAssetBundle.locate(),
      directory: () async => directory,
    );
    final session = AudioServiceSession(
      artwork: ArtworkFiles(
        bundle: RepoAssetBundle.locate(),
        directory: () async => directory,
      ),
    );
    addTearDown(session.close);
    final commands = <RemoteCommand>[];
    final subscription = session.commands.listen(commands.add);
    addTearDown(subscription.cancel);
    return _Fixture._(
      directory: directory,
      artwork: artwork,
      session: session,
      commands: commands,
    );
  }

  const _Fixture._({
    required Directory directory,
    required this.artwork,
    required this.session,
    required this.commands,
  }) : _directory = directory;

  final Directory _directory;
  final ArtworkFiles artwork;
  final AudioServiceSession session;
  final List<RemoteCommand> commands;

  static SessionTrack track({
    PlaylistCover cover = const NoCover(),
    Neighbour previous = Neighbour.unavailable,
    MediaLength length = const KnownLength(duration: Duration(seconds: 490)),
  }) => SessionTrack(
    id: const TrackId('https://audio.test/1.mp3'),
    title: const TrackTitle('01. Vores Symbol'),
    album: const PlaylistTitle('Basis Tekst'),
    cover: cover,
    length: length,
    kind: PlaylistKind.book,
    previous: previous,
    next: Neighbour.available,
  );

  MediaItem get item => switch (session.mediaItem.value) {
    final MediaItem item => item,
    null => fail('no track is shown'),
  };

  PlaybackState get state => session.playbackState.value;

  Uri get copiedCover => Uri.file('${_directory.path}/artwork/basic-text.png');

  Future<void> showPlaying({
    PlaylistCover cover = const NoCover(),
    Neighbour previous = Neighbour.unavailable,
    MediaLength length = const KnownLength(duration: Duration(seconds: 490)),
  }) => session.show(
    track: track(cover: cover, previous: previous, length: length),
    playback: _playing,
  );

  Future<void> pause() => session.update(
    playback: const SessionPlayback(
      status: ActiveStatus.paused,
      position: Duration(seconds: 40),
    ),
  );

  Future<void> pressEveryButton() async {
    await session.play();
    await session.pause();
    await session.skipToNext();
    await session.skipToPrevious();
    await session.fastForward();
    await session.rewind();
    await session.seek(const Duration(seconds: 61));
    await session.click();
    await session.click(MediaButton.next);
    await session.click(MediaButton.previous);
    await session.stop();
    await pumpEventQueue();
  }
}
