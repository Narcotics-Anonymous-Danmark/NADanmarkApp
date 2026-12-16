@Tags(['unit'])
library;

import 'dart:async';

import 'package:adapter_legacy_store/adapter_legacy_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('readAll', () {
    test('asks the native side to read everything', () async {
      final fixture = _Fixture.answering(json: const _DumpJson('{}'));

      await fixture.store.readAll();

      expect(fixture.methodsCalled, [MethodChannelLegacyStore.readAllMethod]);
    });

    test('a JSON dump becomes the found dump without nulls', () async {
      final fixture = _Fixture.answering(
        json: const _DumpJson(
          '{"language":"en","searchRange":30,"theme":null}',
        ),
      );

      final read = await fixture.store.readAll();

      expect(
        read,
        const LegacyStoreFound(
          dump: LegacyStoreDumpDto(language: 'en', searchRange: '30'),
        ),
      );
    });

    test('null means no database', () async {
      final fixture = _Fixture.answeringNull();

      expect(await fixture.store.readAll(), const LegacyStoreAbsent());
    });

    test('a missing plugin also means no database', () async {
      final fixture = _Fixture.withoutPlugin();

      expect(await fixture.store.readAll(), const LegacyStoreAbsent());
    });

    test('a platform error is unreadable', () async {
      final fixture = _Fixture.failing(
        error: PlatformException(code: 'legacy_store', message: 'corrupt'),
      );

      expect(
        await fixture.store.readAll(),
        const LegacyStoreUnreadable(detail: 'legacy_store: corrupt'),
      );
    });

    test('a timeout is unreadable', () async {
      final fixture = _Fixture.neverAnswering();

      expect(await fixture.store.readAll(), isA<LegacyStoreUnreadable>());
    });
  });

  group('decode', () {
    test('text that is not JSON is unreadable', () {
      expect(
        MethodChannelLegacyStore.decode(json: 'nope'),
        isA<LegacyStoreUnreadable>(),
      );
    });

    test('JSON that is not an object is unreadable', () {
      expect(
        MethodChannelLegacyStore.decode(json: '[1]'),
        isA<LegacyStoreUnreadable>(),
      );
    });
  });

  group('legacyStoreOverrides', () {
    test('binds the port', () {
      final container = ProviderContainer(
        overrides: legacyStoreOverrides(timeout: const Duration(seconds: 5)),
      );
      addTearDown(container.dispose);

      expect(
        container.read(legacyStorePortProvider),
        isA<MethodChannelLegacyStore>(),
      );
    });
  });
}

extension type const _DumpJson(String value) {}

final class _Fixture {
  factory _Fixture.answering({required _DumpJson json}) =>
      _Fixture._handling(answer: (call) async => json.value);

  factory _Fixture.answeringNull() =>
      _Fixture._handling(answer: (call) async => null);

  factory _Fixture.failing({required PlatformException error}) =>
      _Fixture._handling(answer: (call) async => throw error);

  factory _Fixture.neverAnswering() =>
      _Fixture._handling(answer: (call) => Completer<Object?>().future);

  factory _Fixture.withoutPlugin() {
    TestWidgetsFlutterBinding.ensureInitialized();
    return _Fixture._();
  }

  factory _Fixture._handling({
    required Future<Object?> Function(MethodCall call) answer,
  }) {
    final fixture = _Fixture.withoutPlugin();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(_channel, (call) {
            fixture.methodsCalled.add(call.method);
            return answer(call);
          });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    return fixture;
  }

  _Fixture._();

  static const MethodChannel _channel = MethodChannel(
    MethodChannelLegacyStore.channelName,
  );

  final MethodChannelLegacyStore store = const MethodChannelLegacyStore(
    channel: _channel,
    timeout: Duration(milliseconds: 200),
  );

  final List<String> methodsCalled = [];
}
