import 'dart:async';

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';

final Provider<GoogleCastEngine> googleCastEngineProvider = Provider((ref) {
  final engine = GoogleCastEngine(
    googleCast: ref.watch(googleCastPortProvider),
    ticker: ref.watch(tickerProvider),
  );
  ref.onDispose(() => unawaited(engine.dispose()));
  return engine;
});

final class GoogleCastEngine implements AudioEnginePort {
  GoogleCastEngine({required this.googleCast, required this.ticker}) {
    _statuses = _Listening(
      cancel: googleCast.statuses.listen(_onStatus).cancel,
    );
  }

  static const Duration positionEvery = Duration(seconds: 1);

  final GoogleCastPort googleCast;
  final Ticker ticker;
  final StreamController<EngineEvent> _events =
      StreamController<EngineEvent>.broadcast();
  _GoogleCastItem _item = const _NoItem();
  _Subscription _statuses = const _NotListening();
  _Subscription _ticks = const _NotListening();

  @override
  Stream<EngineEvent> get events => _events.stream;

  @override
  Future<void> load({
    required EngineItem item,
    required Duration startAt,
    required LoadToken token,
  }) async {
    final pending = _Pending(
      token: token,
      length: item.length,
      intent: _Intent.play,
      seek: const _NoSeek(),
    );
    _item = pending;
    await _stopTicking();
    final result = await googleCast.load(
      media: GoogleCastMedia(
        url: item.url,
        contentType: GoogleCastContentType.of(url: item.url),
        title: item.title,
        album: item.album,
        length: item.length,
        position: startAt,
      ),
    );
    switch ((_item, result)) {
      case (final _Pending current, GoogleCastLoaded())
          when current.token == token:
        _item = _Accepted(
          token: token,
          length: current.length,
          seen: _Seen.notPlaying,
        );
        await _applyPending(pending: current);
      case (final _Pending current, GoogleCastLoadFailed(:final detail))
          when current.token == token:
        _item = const _NoItem();
        _emit(
          event: EngineFailed(
            token: token,
            detail: EngineFailureDetail(detail.text),
          ),
        );
      case (_Pending() || _Accepted() || _NoItem(), GoogleCastLoad()):
        return;
    }
  }

  @override
  Future<void> play() async {
    switch (_item) {
      case final _Pending pending:
        _item = pending.wanting(intent: _Intent.play);
      case _Accepted():
        await googleCast.play();
      case _NoItem():
        return;
    }
  }

  @override
  Future<void> pause() async {
    switch (_item) {
      case final _Pending pending:
        _item = pending.wanting(intent: _Intent.pause);
      case _Accepted():
        await _stopTicking();
        await googleCast.pause();
      case _NoItem():
        return;
    }
  }

  @override
  Future<void> seek({required Duration position}) async {
    switch (_item) {
      case final _Pending pending:
        _item = pending.seeking(
          seek: _SeekTo(position: _atLeastZero(position: position)),
        );
      case _Accepted():
        await googleCast.seek(position: _atLeastZero(position: position));
      case _NoItem():
        return;
    }
  }

  @override
  Future<void> release() async {
    final released = _item;
    _item = const _NoItem();
    await _stopTicking();
    switch (released) {
      case _Accepted():
        await googleCast.pause();
      case _Pending() || _NoItem():
        return;
    }
  }

  Future<void> dispose() async {
    _item = const _NoItem();
    await _stopTicking();
    await _cancel(subscription: _statuses);
    _statuses = const _NotListening();
    await _events.close();
  }

  Future<void> _applyPending({required _Pending pending}) async {
    switch (pending.seek) {
      case _SeekTo(:final position):
        await googleCast.seek(position: position);
      case _NoSeek():
        break;
    }
    switch (pending.intent) {
      case _Intent.pause:
        await googleCast.pause();
      case _Intent.play:
        break;
    }
  }

  void _onStatus(ReceiverStatus status) {
    switch (_item) {
      case final _Accepted accepted:
        _track(accepted: accepted, status: status);
      case _Pending() || _NoItem():
        return;
    }
  }

  void _track({required _Accepted accepted, required ReceiverStatus status}) {
    final measured = _measure(accepted: accepted, length: status.length);
    _item = measured;
    switch ((status.phase, measured.seen)) {
      case (ReceiverPhase.playing, _Seen.notPlaying):
        _item = measured.playing();
        _emit(event: EngineRunning(token: measured.token));
        _startTicking(token: measured.token);
      case (ReceiverPhase.playing, _Seen.playing):
        _startTicking(token: measured.token);
      case (ReceiverPhase.finished, _Seen.playing):
        _item = const _NoItem();
        unawaited(_stopTicking());
        _emit(event: EngineEnded(token: measured.token));
      case (ReceiverPhase.failed, _Seen()):
        _item = const _NoItem();
        unawaited(_stopTicking());
        _emit(
          event: EngineFailed(
            token: measured.token,
            detail: const EngineFailureDetail(
              'Receiver reported a playback error',
            ),
          ),
        );
      case (
        ReceiverPhase.paused ||
            ReceiverPhase.buffering ||
            ReceiverPhase.loading,
        _Seen(),
      ):
        unawaited(_stopTicking());
      case (ReceiverPhase.finished, _Seen.notPlaying):
      case (
        ReceiverPhase.cancelled ||
            ReceiverPhase.interrupted ||
            ReceiverPhase.idle ||
            ReceiverPhase.unknown,
        _Seen(),
      ):
        return;
    }
  }

  _Accepted _measure({
    required _Accepted accepted,
    required MediaLength length,
  }) => switch (length) {
    final KnownLength known when known != accepted.length => _announce(
      accepted: accepted.measured(length: known),
      length: known,
    ),
    KnownLength() || UnknownLength() => accepted,
  };

  _Accepted _announce({
    required _Accepted accepted,
    required KnownLength length,
  }) {
    _emit(
      event: EngineLength(token: accepted.token, length: length.duration),
    );
    return accepted;
  }

  void _startTicking({required LoadToken token}) {
    switch (_ticks) {
      case _Listening():
        return;
      case _NotListening():
        _ticks = _Listening(
          cancel: ticker
              .every(period: positionEvery)
              .listen((_) => unawaited(_tick(token: token)))
              .cancel,
        );
    }
  }

  Future<void> _tick({required LoadToken token}) async {
    final read = await googleCast.position();
    switch ((_item, read)) {
      case (
            _Accepted(token: final current, seen: _Seen.playing),
            ReceiverAt(:final position),
          )
          when current == token:
        _emit(
          event: EnginePosition(token: token, position: position),
        );
      case (_Accepted() || _Pending() || _NoItem(), ReceiverPosition()):
        return;
    }
  }

  Future<void> _stopTicking() async {
    final ticks = _ticks;
    _ticks = const _NotListening();
    await _cancel(subscription: ticks);
  }

  static Future<void> _cancel({required _Subscription subscription}) async {
    switch (subscription) {
      case _Listening(:final cancel):
        await cancel();
      case _NotListening():
        return;
    }
  }

  static Duration _atLeastZero({required Duration position}) =>
      position < Duration.zero ? Duration.zero : position;

  void _emit({required EngineEvent event}) {
    if (!_events.isClosed) {
      _events.add(event);
    }
  }
}

enum _Intent { play, pause }

enum _Seen { notPlaying, playing }

sealed class _PendingSeek {
  const _PendingSeek();
}

final class _NoSeek extends _PendingSeek {
  const _NoSeek();
}

final class _SeekTo extends _PendingSeek {
  const _SeekTo({required this.position});

  final Duration position;
}

sealed class _GoogleCastItem {
  const _GoogleCastItem();
}

final class _NoItem extends _GoogleCastItem {
  const _NoItem();
}

final class _Pending extends _GoogleCastItem {
  const _Pending({
    required this.token,
    required this.length,
    required this.intent,
    required this.seek,
  });

  final LoadToken token;
  final MediaLength length;
  final _Intent intent;
  final _PendingSeek seek;

  _Pending wanting({required _Intent intent}) =>
      _Pending(token: token, length: length, intent: intent, seek: seek);

  _Pending seeking({required _PendingSeek seek}) =>
      _Pending(token: token, length: length, intent: intent, seek: seek);
}

final class _Accepted extends _GoogleCastItem {
  const _Accepted({
    required this.token,
    required this.length,
    required this.seen,
  });

  final LoadToken token;
  final MediaLength length;
  final _Seen seen;

  _Accepted playing() =>
      _Accepted(token: token, length: length, seen: _Seen.playing);

  _Accepted measured({required MediaLength length}) =>
      _Accepted(token: token, length: length, seen: seen);
}

sealed class _Subscription {
  const _Subscription();
}

final class _NotListening extends _Subscription {
  const _NotListening();
}

final class _Listening extends _Subscription {
  const _Listening({required this.cancel});

  final Future<void> Function() cancel;
}
