@Tags(['unit'])
library;

import 'package:na_cli/src/boundary/app_store_wire.dart';
import 'package:na_cli/src/boundary/tool_wire.dart';
import 'package:na_cli/src/boundary/wire_json.dart';
import 'package:test/test.dart';

void main() {
  group('object', () {
    test('decodes an object through its DTO', () {
      final read = _wire.object(
        text: '{"flutter":"3.41.3"}',
        fromJson: FvmConfigDto.fromJson,
      );

      expect((read as WireDecoded<FvmConfigDto>).value.flutter, '3.41.3');
    });

    test('rejects malformed text', () {
      final read = _wire.object(text: '{', fromJson: AscListDto.fromJson);

      expect(read, isA<WireRejected<AscListDto>>());
    });

    test('rejects a list', () {
      final read = _wire.object(text: '[]', fromJson: AscListDto.fromJson);

      expect(read, isA<WireRejected<AscListDto>>());
    });

    test('rejects an object of the wrong shape', () {
      final read = _wire.object(
        text: '{"data":"x"}',
        fromJson: AscListDto.fromJson,
      );

      expect(read, isA<WireRejected<AscListDto>>());
    });
  });

  group('objects', () {
    test('keeps the rows that decode and skips the rest', () {
      final read = _wire.objects(
        text:
            '[{"id":"a","emulator":true},3,'
            '{"id":7,"emulator":"yes"}]',
        fromJson: FlutterDeviceDto.fromJson,
      );

      final devices = (read as WireDecoded<List<FlutterDeviceDto>>).value;
      expect(devices.map((final device) => device.id), ['a', '7']);
      expect(devices.map((final device) => device.emulator), [true, null]);
    });

    test('rejects an object', () {
      final read = _wire.objects(
        text: '{}',
        fromJson: FlutterDeviceDto.fromJson,
      );

      expect(read, isA<WireRejected<List<FlutterDeviceDto>>>());
    });

    test('rejects malformed text', () {
      final read = _wire.objects(
        text: 'nope',
        fromJson: FlutterDeviceDto.fromJson,
      );

      expect(read, isA<WireRejected<List<FlutterDeviceDto>>>());
    });
  });

  group('textEntries', () {
    test('keeps only text values', () {
      final read = _wire.textEntries(text: '{"a":"1","b":2,"c":null}');

      expect((read as WireDecoded<Map<String, String>>).value, {'a': '1'});
    });

    test('rejects lists', () {
      expect(_wire.textEntries(text: '[]'), isA<WireRejected<Object?>>());
    });

    test('rejects malformed text', () {
      expect(_wire.textEntries(text: '{'), isA<WireRejected<Object?>>());
    });
  });

  group('LenientText', () {
    test('reads text', () {
      expect(const LenientText().fromJson('a'), 'a');
    });

    test('reads numbers as text', () {
      expect(const LenientText().fromJson(2.5), '2.5');
    });

    test('rejects flags', () {
      expect(const LenientText().fromJson(true), isNull);
    });

    test('writes text', () {
      expect(const LenientText().toJson('a'), 'a');
    });
  });

  group('LenientFlag', () {
    test('reads flags', () {
      expect(const LenientFlag().fromJson(false), isFalse);
    });

    test('rejects text', () {
      expect(const LenientFlag().fromJson('true'), isNull);
    });

    test('writes flags', () {
      expect(const LenientFlag().toJson(true), isTrue);
    });
  });

  group('encode', () {
    test('writes compact JSON', () {
      final json = const VersionInfoDto(
        version: '2.0.0',
        build: 1,
        versionCode: 1120000001,
        tag: 'v2.0.0',
      ).toJson();

      final text = _wire.encode(json: json);

      expect(
        text,
        '{"version":"2.0.0","build":1,"versionCode":1120000001,'
        '"tag":"v2.0.0"}',
      );
    });
  });
}

const WireJson _wire = WireJson();
