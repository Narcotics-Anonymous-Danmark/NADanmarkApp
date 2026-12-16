import 'dart:async';

import 'package:flutter/services.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:na_testing/na_testing.dart';

extension type const PlaybackErrorCode(int value) {}

extension type const PlaybackErrorMessage(String text) {}

enum LoadAnswer { ready, refuse }

sealed class PlaybackProblem {
  const PlaybackProblem();
}

final class NoProblem extends PlaybackProblem {
  const NoProblem();
}

final class Problem extends PlaybackProblem {
  const Problem({required this.code, required this.message});

  final PlaybackErrorCode code;
  final PlaybackErrorMessage message;
}

final class JustAudioPlatformMimic extends JustAudioPlatform {
  JustAudioPlatformMimic({this.answer = LoadAnswer.ready});

  final List<JustAudioPlayerMimic> players = [];
  LoadAnswer answer;

  JustAudioPlayerMimic get player => players.last;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final player = JustAudioPlayerMimic(request.id, platform: this);
    players.add(player);
    return player;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async => DisposePlayerResponse();

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async => DisposeAllPlayersResponse();
}

final class JustAudioPlayerMimic extends AudioPlayerPlatform {
  JustAudioPlayerMimic(super.id, {required JustAudioPlatformMimic platform})
    : _platform = platform;

  static const Duration _length = Duration(seconds: 300);

  final JustAudioPlatformMimic _platform;
  final StreamController<PlaybackEventMessage> _events =
      StreamController<PlaybackEventMessage>.broadcast();
  final List<LoadRequest> loads = [];
  final List<Duration> seeks = [];
  CallCount plays = const CallCount(0);
  CallCount pauses = const CallCount(0);

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  void emit({
    required ProcessingStateMessage state,
    Duration position = Duration.zero,
  }) => _events.add(
    _message(state: state, position: position, problem: const NoProblem()),
  );

  void emitError({
    required PlaybackErrorCode code,
    required PlaybackErrorMessage message,
  }) => _events.add(
    _message(
      state: ProcessingStateMessage.idle,
      position: Duration.zero,
      problem: Problem(code: code, message: message),
    ),
  );

  PlaybackEventMessage _message({
    required ProcessingStateMessage state,
    required Duration position,
    required PlaybackProblem problem,
  }) => PlaybackEventMessage(
    processingState: state,
    updateTime: DateTime.utc(2026),
    updatePosition: position,
    bufferedPosition: position,
    duration: _length,
    icyMetadata: null,
    currentIndex: 0,
    androidAudioSessionId: null,
    errorCode: switch (problem) {
      Problem(:final code) => code.value,
      NoProblem() => null,
    },
    errorMessage: switch (problem) {
      Problem(:final message) => message.text,
      NoProblem() => null,
    },
  );

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    loads.add(request);
    switch (_platform.answer) {
      case LoadAnswer.refuse:
        throw PlatformException(code: '404', message: 'not found');
      case LoadAnswer.ready:
        emit(
          state: ProcessingStateMessage.ready,
          position: request.initialPosition ?? Duration.zero,
        );
        return LoadResponse(duration: _length);
    }
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    plays = plays.next;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    pauses = pauses.next;
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    final position = request.position ?? Duration.zero;
    seeks.add(position);
    emit(state: ProcessingStateMessage.ready, position: position);
    return SeekResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();

  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
    SetSkipSilenceRequest request,
  ) async => SetSkipSilenceResponse();

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async => SetShuffleModeResponse();

  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
    SetShuffleOrderRequest request,
  ) async => SetShuffleOrderResponse();

  @override
  Future<SetAutomaticallyWaitsToMinimizeStallingResponse>
  setAutomaticallyWaitsToMinimizeStalling(
    SetAutomaticallyWaitsToMinimizeStallingRequest request,
  ) async => SetAutomaticallyWaitsToMinimizeStallingResponse();

  @override
  Future<SetCanUseNetworkResourcesForLiveStreamingWhilePausedResponse>
  setCanUseNetworkResourcesForLiveStreamingWhilePaused(
    SetCanUseNetworkResourcesForLiveStreamingWhilePausedRequest request,
  ) async => SetCanUseNetworkResourcesForLiveStreamingWhilePausedResponse();

  @override
  Future<SetPreferredPeakBitRateResponse> setPreferredPeakBitRate(
    SetPreferredPeakBitRateRequest request,
  ) async => SetPreferredPeakBitRateResponse();

  @override
  Future<SetAllowsExternalPlaybackResponse> setAllowsExternalPlayback(
    SetAllowsExternalPlaybackRequest request,
  ) async => SetAllowsExternalPlaybackResponse();

  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
    SetAndroidAudioAttributesRequest request,
  ) async => SetAndroidAudioAttributesResponse();

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async {
    await _events.close();
    return DisposeResponse();
  }
}
