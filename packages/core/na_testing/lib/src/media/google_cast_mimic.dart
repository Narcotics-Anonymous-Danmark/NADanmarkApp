import 'dart:async';

import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/src/builders/test_values.dart';

enum GoogleCastLoadAnswer { accept, fail, hold }

final class GoogleCastMimic implements GoogleCastPort {
  GoogleCastMimic({required this.startsWith, required this.receiverAt});

  GoogleCastSession startsWith;
  Duration receiverAt;
  GoogleCastLoadAnswer answer = GoogleCastLoadAnswer.accept;
  List<GoogleCastMedia> loads = const [];
  List<Duration> seeks = const [];
  CallCount plays = const CallCount(0);
  CallCount pauses = const CallCount(0);
  CallCount chooses = const CallCount(0);
  CallCount starts = const CallCount(0);
  final StreamController<GoogleCastSession> _sessions =
      StreamController<GoogleCastSession>.broadcast(sync: true);
  final StreamController<ReceiverStatus> _statuses =
      StreamController<ReceiverStatus>.broadcast(sync: true);
  Completer<GoogleCastLoad> _held = Completer<GoogleCastLoad>();

  GoogleCastMedia get lastLoad => loads.last;

  @override
  Stream<GoogleCastSession> get sessions => _sessions.stream;

  @override
  Stream<ReceiverStatus> get statuses => _statuses.stream;

  @override
  Future<GoogleCastSession> start() async {
    starts = starts.next;
    return startsWith;
  }

  @override
  Future<void> choose() async {
    chooses = chooses.next;
  }

  @override
  Future<GoogleCastLoad> load({required GoogleCastMedia media}) async {
    loads = List.unmodifiable([...loads, media]);
    receiverAt = media.position;
    return switch (answer) {
      GoogleCastLoadAnswer.accept => const GoogleCastLoaded(),
      GoogleCastLoadAnswer.fail => const GoogleCastLoadFailed(
        detail: GoogleCastFailureDetail('Load failed: 2100'),
      ),
      GoogleCastLoadAnswer.hold => _held.future,
    };
  }

  void acceptHeld() {
    answer = GoogleCastLoadAnswer.accept;
    _held.complete(const GoogleCastLoaded());
    _held = Completer<GoogleCastLoad>();
  }

  @override
  Future<void> play() async {
    plays = plays.next;
  }

  @override
  Future<void> pause() async {
    pauses = pauses.next;
  }

  @override
  Future<void> seek({required Duration position}) async {
    seeks = List.unmodifiable([...seeks, position]);
    receiverAt = position;
  }

  @override
  Future<ReceiverPosition> position() async => ReceiverAt(position: receiverAt);

  void session({required GoogleCastSession session}) {
    startsWith = session;
    _sessions.add(session);
  }

  void report({
    required ReceiverPhase phase,
    Duration position = Duration.zero,
    MediaLength length = const UnknownLength(),
  }) {
    receiverAt = position;
    _statuses.add(
      ReceiverStatus(phase: phase, position: position, length: length),
    );
  }

  Future<void> dispose() async {
    await _sessions.close();
    await _statuses.close();
  }
}
