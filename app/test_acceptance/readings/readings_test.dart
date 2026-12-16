@Tags(['acceptance'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';

import '../support/media.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: The seven readings', () {
    testWidgets('Seven readings available', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openSelector();

      expect(fixture.shownTitles, _titles.toSet());
    });

    testWidgets('Steps and traditions are numbered', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(reading: const NaLabel('Sådan virker det'));

      for (var number = 1; number <= 12; number += 1) {
        expect(find.byKey(Key('reading-item-$number')), findsOneWidget);
      }

      await fixture.pick(reading: const NaLabel("NA's Tolv Traditioner"));

      expect(find.byKey(const Key('reading-item-1')), findsOneWidget);
      expect(find.byKey(const Key('reading-item-12')), findsOneWidget);
      expect(find.byKey(const Key('reading-item-13')), findsNothing);
    });
  });

  group('Requirement: Selection', () {
    testWidgets('First reading by default', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.heading, 'Hvem er en addict?');
      expect(fixture.selectorValue, 'Hvem er en addict?');
    });

    testWidgets('Selecting another reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(reading: const NaLabel('Vi kommer i bedring'));

      expect(fixture.heading, 'Vi kommer i bedring');
      expect(fixture.selectorValue, 'Vi kommer i bedring');
    });

    testWidgets('Cancelling keeps the reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.pick(reading: const NaLabel('Hvorfor er vi her?'));

      await fixture.openSelectorThenCancel();

      expect(fixture.heading, 'Hvorfor er vi her?');
    });
  });

  group('Requirement: Card appearance', () {
    testWidgets('Colour follows the reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(reading: const NaLabel('Sådan virker det'));

      expect(fixture.pageColour, const Color(0xFFFFFFFF));
      expect(
        fixture.cardDecoration,
        isA<BoxDecoration>()
            .having((box) => box.color, 'colour', const Color(0xFFFFFFFF))
            .having((box) => box.border?.top.width, 'border', 2)
            .having(
              (box) => box.border?.top.color,
              'border colour',
              const Color(0xFF000000),
            ),
      );
    });
  });

  group('Requirement: Text remains Danish', () {
    testWidgets('English UI keeps Danish readings', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(find.text('Group readings'), findsWidgets);
      expect(find.text('Please select'), findsNothing);
      expect(fixture.heading, 'Hvem er en addict?');
    });

    testWidgets('Readings that cannot be read', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        readings: _Readings.unreadable,
      );

      await fixture.openFromMenu();

      expect(pageText('The readings could not be loaded.'), findsOneWidget);
    });
  });
}

const List<String> _titles = [
  'Hvem er en addict?',
  "Hvad er NA's program?",
  'Hvorfor er vi her?',
  'Sådan virker det',
  "NA's Tolv Traditioner",
  'Vi kommer i bedring',
  'Bare for i dag',
];

enum _Readings { readable, unreadable }

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  static const Key _selector = Key('readings-select');

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Readings readings = _Readings.readable,
  }) async {
    final app = await pumpAt(
      tester: tester,
      location: switch (readings) {
        _Readings.readable => readingsPath,
        _Readings.unreadable => audiobooksPath,
      },
    );
    addTearDown(app.dispose);
    switch (readings) {
      case _Readings.readable:
        break;
      case _Readings.unreadable:
        app.container.readings.outcome = const Err(
          error: UnavailableFailure(what: 'missing'),
        );
    }
    return _Fixture._(tester: tester);
  }

  String get heading =>
      _tester.widget<Text>(find.byKey(const Key('reading-heading'))).data ?? '';

  String get selectorValue =>
      _tester.widget<NaSelectRow>(find.byKey(_selector)).value;

  Color get pageColour => _tester
      .widget<ColoredBox>(find.byKey(const Key('readings-background')))
      .color;

  Decoration get cardDecoration => _tester
      .widget<DecoratedBox>(find.byKey(const Key('reading-card')))
      .decoration;

  Set<String> get shownTitles => _tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data)
      .whereType<String>()
      .where(_titles.contains)
      .toSet();

  Future<void> pick({required NaLabel reading}) => chooseOption(
    tester: _tester,
    row: _selector,
    option: reading.value,
  );

  Future<void> openSelector() async {
    await _tester.tap(find.byKey(_selector));
    await settle(_tester);
  }

  Future<void> openSelectorThenCancel() async {
    await openSelector();
    await _tester.tap(find.text('Cancel').last);
    await settle(_tester);
  }

  Future<void> openFromMenu() async {
    await openMenu(_tester);
    await _tester.tap(find.byKey(const Key('menu-groupReadings')));
    await settle(_tester);
  }
}
