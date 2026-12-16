@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/meetings.dart';

void main() {
  group('Resolving a meeting from the Danish root', () {
    test('shared ids win when their count matches the keys', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [FormatKey('LUK'), FormatKey('BFID')],
        ids: const [FormatId(4), FormatId(14)],
      );

      expect(names, ['Lukket', 'Bare For I Dag']);
    });

    test('ids are ignored when the counts differ', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [FormatKey('ÅM'), FormatKey('BT')],
        ids: const [FormatId(4)],
      );

      expect(names, ['Åben Møde', 'Basis Tekst']);
    });

    test('ids are ignored for meetings aggregated with a root server id', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [FormatKey('ÅM')],
        ids: const [FormatId(4)],
        origin: MeetingOrigin.denmarkAggregated,
      );

      expect(names, ['Åben Møde']);
    });

    test('an unknown id falls back to the key', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [FormatKey('BT')],
        ids: const [FormatId(999)],
      );

      expect(names, ['Basis Tekst']);
    });

    test('keys match case-insensitively when unambiguous', () {
      final fixture = _Fixture();

      final names = fixture.names(keys: const [FormatKey('bt')]);

      expect(names, ['Basis Tekst']);
    });

    test('an English key resolves to the Danish definition', () {
      final fixture = _Fixture();

      final names = fixture.names(keys: const [FormatKey('O')]);

      expect(names, ['Åben Møde']);
    });

    test('an unknown key is shown raw', () {
      final fixture = _Fixture();

      final formats = fixture.formatsOf(keys: const [FormatKey('XYZ')]);

      expect(formats, [MeetingFormat.unresolved(key: const FormatKey('XYZ'))]);
    });

    test('an unknown key is content', () {
      final fixture = _Fixture();

      final formats = fixture.formatsOf(keys: const [FormatKey('XYZ')]);

      expect(formats.single.category, FormatCategory.content);
    });

    test('no keys means no formats', () {
      final fixture = _Fixture();

      expect(fixture.names(keys: const []), isEmpty);
    });
  });

  group('Resolving a meeting from another root', () {
    test('English keys resolve to the display language key', () {
      final fixture = _Fixture();

      final formats = fixture.formatsOf(
        keys: const [FormatKey('O')],
        origin: MeetingOrigin.otherRoot,
      );

      expect(formats.single.key, const FormatKey('ÅM'));
    });

    test('English keys are shown in the display language', () {
      final fixture = _Fixture();

      final formats = fixture.formatsOf(
        keys: const [FormatKey('O')],
        origin: MeetingOrigin.otherRoot,
      );

      expect(formats.single.name, const FormatName('Åben Møde'));
    });

    test('a Danish key stays raw', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [FormatKey('ÅM')],
        origin: MeetingOrigin.otherRoot,
      );

      expect(names, ['ÅM']);
    });
  });

  group('Ordering and duplicates', () {
    test('category order first, then the order of the meeting', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [
          FormatKey('BT'),
          FormatKey('ST'),
          FormatKey('ÅM'),
          FormatKey('ENG'),
          FormatKey('HV'),
          FormatKey('XYZ'),
          FormatKey('BFID'),
        ],
      );

      expect(names, [
        'Stempelmøde',
        'Engelsk Møde',
        'Åben Møde',
        'Handicap venlig',
        'Basis Tekst',
        'XYZ',
        'Bare For I Dag',
      ]);
    });

    test('keys resolving to the same format collapse to one', () {
      final fixture = _Fixture();

      final names = fixture.names(
        keys: const [FormatKey('ÅM'), FormatKey('O')],
      );

      expect(names, ['Åben Møde']);
    });
  });

  group('Ambiguous lower-case keys', () {
    test('an exact key still resolves', () {
      final fixture = _Fixture.withRows(rows: _ambiguousRows());

      expect(fixture.names(keys: const [FormatKey('Se')]), ['Se']);
    });

    test(
      'the ambiguous lower-case key resolves to none, even after a third row',
      () {
        final fixture = _Fixture.withRows(rows: _ambiguousRows());

        expect(fixture.names(keys: const [FormatKey('se')]), ['se']);
      },
    );
  });

  group('Display language', () {
    test('English names in English', () {
      final fixture = _Fixture(display: FormatLanguageCode.english);

      final names = fixture.names(
        keys: const [FormatKey('ÅM')],
        ids: const [FormatId(17)],
      );

      expect(names, ['Open']);
    });

    test('a Danish-only format keeps its Danish name in English', () {
      final fixture = _Fixture(display: FormatLanguageCode.english);

      final names = fixture.names(
        keys: const [FormatKey('ST')],
        ids: const [FormatId(55)],
      );

      expect(names, ['Stempelmøde']);
    });

    test('the display language follows Danish', () {
      expect(
        FormatLanguageCode.displayFor(language: Language.danish),
        FormatLanguageCode.danish,
      );
    });

    test('the display language follows English', () {
      expect(
        FormatLanguageCode.displayFor(language: Language.english),
        FormatLanguageCode.english,
      );
    });
  });

  group('Format definitions', () {
    test('format_type_enum ALERT maps to alert', () {
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('ALERT')),
        FormatCategory.alert,
      );
    });

    test('format_type_enum LANG maps to language', () {
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('LANG')),
        FormatCategory.language,
      );
    });

    test('format_type_enum FC3, O and C map to audience', () {
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('FC3')),
        FormatCategory.audience,
      );
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('O')),
        FormatCategory.audience,
      );
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('C')),
        FormatCategory.audience,
      );
    });

    test('format_type_enum FC2 maps to facility', () {
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('FC2')),
        FormatCategory.facility,
      );
    });

    test('format_type_enum FC1 and blank map to content', () {
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('FC1')),
        FormatCategory.content,
      );
      expect(
        FormatCategory.fromTypeEnum(typeEnum: const FormatTypeCode('')),
        FormatCategory.content,
      );
    });

    test('a blank name falls back to the key', () {
      final format = MeetingFormat.fromRow(
        row: aFormatRow(key: 'K', name: ' ', description: ''),
      );

      expect(format.name, const FormatName('K'));
    });

    test('a blank description is none', () {
      final format = MeetingFormat.fromRow(
        row: aFormatRow(key: 'K', name: ' ', description: ''),
      );

      expect(format.description, const NoDescription());
    });

    test('a description is kept', () {
      expect(
        MeetingFormat.fromRow(row: aFormatRow()).description,
        const Described(text: FormatDescriptionText('Alle er velkomne')),
      );
    });

    test('rows without a key are ignored', () {
      final fixture = _Fixture.withRows(rows: [aFormatRow(id: 1, key: ' ')]);

      final names = fixture.names(
        keys: const [FormatKey('ÅM')],
        ids: const [FormatId(1)],
      );

      expect(names, ['ÅM']);
    });

    test('rows compare by value', () {
      expect(aFormatRow(), aFormatRow());
      expect(aFormatRow().hashCode, aFormatRow().hashCode);
    });

    test('rows describe themselves', () {
      expect(aFormatRow().toString(), 'FormatRow(17, ÅM, da)');
    });

    test('formats describe themselves', () {
      expect(
        MeetingFormat.fromRow(row: aFormatRow()).toString(),
        'MeetingFormat(ÅM, Åben Møde, audience)',
      );
    });

    test('descriptions compare by value', () {
      expect(
        const Described(text: FormatDescriptionText('a')),
        const Described(text: FormatDescriptionText('a')),
      );
    });

    test('the empty index resolves nothing', () {
      expect(
        FormatIndex.empty.formatsOf(
          codes: MeetingFormatCodes.none,
          origin: MeetingOrigin.denmark,
        ),
        isEmpty,
      );
    });
  });
}

List<FormatRow> _ambiguousRows() => [
  aFormatRow(id: 90, key: 'Se', name: 'Se'),
  aFormatRow(id: 91, key: 'SE', name: 'SE'),
  aFormatRow(id: 92, key: 'sE', name: 'sE'),
];

final class _Fixture {
  factory _Fixture({FormatLanguageCode display = FormatLanguageCode.danish}) =>
      _Fixture._(
        index: FormatIndex.build(rows: recordedFormatRows(), display: display),
      );

  factory _Fixture.withRows({required List<FormatRow> rows}) => _Fixture._(
    index: FormatIndex.build(rows: rows, display: FormatLanguageCode.danish),
  );

  const _Fixture._({required FormatIndex index}) : _index = index;

  final FormatIndex _index;

  List<MeetingFormat> formatsOf({
    required List<FormatKey> keys,
    List<FormatId> ids = const [],
    MeetingOrigin origin = MeetingOrigin.denmark,
  }) => _index.formatsOf(
    codes: MeetingFormatCodes(keys: keys, sharedIds: ids),
    origin: origin,
  );

  List<String> names({
    required List<FormatKey> keys,
    List<FormatId> ids = const [],
    MeetingOrigin origin = MeetingOrigin.denmark,
  }) => List.unmodifiable(
    formatsOf(
      keys: keys,
      ids: ids,
      origin: origin,
    ).map((format) => format.name.value),
  );
}
