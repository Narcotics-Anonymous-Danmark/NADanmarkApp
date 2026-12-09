import 'package:meta/meta.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/src/unbound_port.dart';
import 'package:riverpod/riverpod.dart';

extension type const GoogleCastFailureDetail(String text) {}

@immutable
sealed class GoogleCastLoad {
  const GoogleCastLoad();
}

final class GoogleCastLoaded extends GoogleCastLoad {
  const GoogleCastLoaded();

  @override
  int get hashCode => (GoogleCastLoaded).hashCode;

  @override
  bool operator ==(Object other) => other is GoogleCastLoaded;
}

final class GoogleCastLoadFailed extends GoogleCastLoad {
  const GoogleCastLoadFailed({required this.detail});

  final GoogleCastFailureDetail detail;

  @override
  int get hashCode => Object.hash(GoogleCastLoadFailed, detail);

  @override
  bool operator ==(Object other) =>
      other is GoogleCastLoadFailed && other.detail == detail;

  @override
  String toString() => 'GoogleCastLoadFailed(${detail.text})';
}

@immutable
sealed class ReceiverPosition {
  const ReceiverPosition();
}

final class ReceiverAt extends ReceiverPosition {
  const ReceiverAt({required this.position});

  final Duration position;

  @override
  int get hashCode => Object.hash(ReceiverAt, position);

  @override
  bool operator ==(Object other) =>
      other is ReceiverAt && other.position == position;

  @override
  String toString() => 'ReceiverAt(${position.inSeconds} s)';
}

final class ReceiverPositionUnknown extends ReceiverPosition {
  const ReceiverPositionUnknown();

  @override
  int get hashCode => (ReceiverPositionUnknown).hashCode;

  @override
  bool operator ==(Object other) => other is ReceiverPositionUnknown;
}

abstract interface class GoogleCastPort {
  Stream<GoogleCastSession> get sessions;

  Stream<ReceiverStatus> get statuses;

  Future<GoogleCastSession> start();

  Future<void> choose();

  Future<GoogleCastLoad> load({required GoogleCastMedia media});

  Future<void> play();

  Future<void> pause();

  Future<void> seek({required Duration position});

  Future<ReceiverPosition> position();
}

final Provider<GoogleCastPort> googleCastPortProvider = unboundPort(
  portName: 'GoogleCastPort',
);
