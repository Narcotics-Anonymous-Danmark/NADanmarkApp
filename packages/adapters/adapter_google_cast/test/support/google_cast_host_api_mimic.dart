import 'package:adapter_google_cast/src/generated/google_cast_api.g.dart';
import 'package:flutter/services.dart';

enum NativeCastAnswer { succeed, fail }

enum CastFlag { on, off }

extension type const CastDeviceNameText(String value) {}

extension type const CastSeconds(double value) {}

extension type const CastHostCall(String value) {}

sealed class ReceiverPositionScript {
  const ReceiverPositionScript();
}

final class AtSeconds extends ReceiverPositionScript {
  const AtSeconds({required this.seconds});

  final CastSeconds seconds;
}

final class NoPosition extends ReceiverPositionScript {
  const NoPosition();
}

sealed class DeviceNameState {
  const DeviceNameState();
}

final class Named extends DeviceNameState {
  const Named({required this.name});

  final CastDeviceNameText name;
}

final class NoDeviceName extends DeviceNameState {
  const NoDeviceName();
}

final class CastSessionScript {
  const CastSessionScript({
    this.available = CastFlag.on,
    this.connected = CastFlag.off,
    this.connecting = CastFlag.off,
    this.deviceName = const NoDeviceName(),
  });

  final CastFlag available;
  final CastFlag connected;
  final CastFlag connecting;
  final DeviceNameState deviceName;

  SessionStateMessage get message => SessionStateMessage(
    available: switch (available) {
      CastFlag.on => true,
      CastFlag.off => false,
    },
    connected: switch (connected) {
      CastFlag.on => true,
      CastFlag.off => false,
    },
    connecting: switch (connecting) {
      CastFlag.on => true,
      CastFlag.off => false,
    },
    deviceName: switch (deviceName) {
      Named(:final name) => name.value,
      NoDeviceName() => null,
    },
  );
}

final class GoogleCastHostApiMimic extends GoogleCastHostApi {
  GoogleCastHostApiMimic({
    required this.session,
    required this.answer,
    required this.receiverAt,
  });

  final SessionStateMessage session;
  final NativeCastAnswer answer;
  final ReceiverPositionScript receiverAt;
  final List<String> calls = [];
  final List<LoadRequestMessage> loads = [];
  final List<double> seeks = [];

  void _record(CastHostCall call) {
    calls.add(call.value);
    switch (answer) {
      case NativeCastAnswer.fail:
        throw PlatformException(code: 'session', message: 'No session');
      case NativeCastAnswer.succeed:
        return;
    }
  }

  @override
  Future<SessionStateMessage> start() async {
    _record(const CastHostCall('start'));
    return session;
  }

  @override
  Future<void> choose() async => _record(const CastHostCall('choose'));

  @override
  Future<void> load(LoadRequestMessage request) async {
    loads.add(request);
    _record(const CastHostCall('load'));
  }

  @override
  Future<void> play() async => _record(const CastHostCall('play'));

  @override
  Future<void> pause() async => _record(const CastHostCall('pause'));

  @override
  Future<void> seek(double seconds) async {
    seeks.add(seconds);
    _record(const CastHostCall('seek'));
  }

  @override
  Future<double?> position() async {
    _record(const CastHostCall('position'));
    return switch (receiverAt) {
      AtSeconds(:final seconds) => seconds.value,
      NoPosition() => null,
    };
  }
}
