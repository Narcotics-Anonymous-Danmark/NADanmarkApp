@Tags(['unit'])
library;

import 'package:na_ports/na_ports.dart';
import 'package:test/test.dart';

void main() {
  group('engine events', () {
    test('carry their token', () {
      final token = LoadToken();

      final events = <EngineEvent>[
        EngineRunning(token: token),
        EngineLength(token: token, length: const Duration(seconds: 3)),
        EnginePosition(token: token, position: const Duration(seconds: 1)),
        EngineEnded(token: token),
        EngineFailed(token: token, detail: const EngineFailureDetail('404')),
      ];

      expect(events.every((event) => event.token == token), isTrue);
    });
  });

  group('remote commands', () {
    test('are distinct values', () {
      final commands = _remoteCommands.map((build) => build()).toList();

      expect(
        commands.map((command) => command.runtimeType).toSet(),
        hasLength(9),
      );
    });

    test('a seek carries its position', () {
      final commands = _remoteCommands.map((build) => build()).toList();

      expect(commands.whereType<RemoteSeek>().single.position.inSeconds, 9);
    });
  });
}

const RemoteSeek Function({required Duration position}) _seek = RemoteSeek.new;

final List<RemoteCommand Function()> _remoteCommands = [
  RemotePlay.new,
  RemotePause.new,
  RemoteToggle.new,
  RemoteNext.new,
  RemotePrevious.new,
  RemoteSkipForward.new,
  RemoteSkipBackward.new,
  () => _seek(position: const Duration(seconds: 9)),
  RemoteStop.new,
];
