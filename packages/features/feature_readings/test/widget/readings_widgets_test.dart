@Tags(['widget'])
library;

import 'package:adapter_assets/adapter_assets.dart';
import 'package:feature_readings/feature_readings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('first reading', () {
    testWidgets('first reading by default', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.heading, 'Hvem er en addict?');
      expect(fixture.selected, 'Hvem er en addict?');
      expect(find.text('Vælg venligst'), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'readings_first');
      await expectAccessible(tester);
    });

    testWidgets('the first reading has its colour', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.background, const Color(0xFF9AD9E8));
    });
  });

  group('choosing a reading', () {
    testWidgets('seven readings available', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openSelector();

      for (final title in [
        'Hvem er en addict?',
        "Hvad er NA's program?",
        'Hvorfor er vi her?',
        'Sådan virker det',
        "NA's Tolv Traditioner",
        'Vi kommer i bedring',
        'Bare for i dag',
      ]) {
        expect(find.text(title), findsWidgets, reason: title);
      }
    });

    testWidgets('selecting another reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(title: const ReadingTitle('Vi kommer i bedring'));

      expect(fixture.heading, 'Vi kommer i bedring');
      expect(fixture.selected, 'Vi kommer i bedring');
    });

    testWidgets('the background follows the selected reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(title: const ReadingTitle('Vi kommer i bedring'));

      expect(fixture.background, const Color(0xFF55CC80));
    });

    testWidgets('cancelling keeps the reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.pick(title: const ReadingTitle('Hvorfor er vi her?'));

      await fixture.openSelector();
      await fixture.cancel();

      expect(fixture.heading, 'Hvorfor er vi her?');
    });
  });

  group('numbered readings', () {
    testWidgets('steps are numbered', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(title: const ReadingTitle('Sådan virker det'));

      expect(find.byKey(const Key('reading-item-1')), findsOneWidget);
      expect(find.byKey(const Key('reading-item-12')), findsOneWidget);
      expect(find.text('12.'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'readings_steps');
    });

    testWidgets('the colour follows the reading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.pick(title: const ReadingTitle('Sådan virker det'));

      expect(fixture.background, const Color(0xFFFFFFFF));
      expect(
        fixture.cardDecoration,
        isA<BoxDecoration>()
            .having((box) => box.color, 'color', const Color(0xFFFFFFFF))
            .having((box) => box.border?.top.width, 'border', 2),
      );
    });

    testWidgets('the traditions follow the steps', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.pick(title: const ReadingTitle('Sådan virker det'));

      await fixture.pick(title: const ReadingTitle("NA's Tolv Traditioner"));

      expect(fixture.heading, 'Narcotics Anonymous’ Tolv Traditioner');
      expect(find.byKey(const Key('reading-item-12')), findsOneWidget);
    });
  });

  group('language and failures', () {
    testWidgets('English UI keeps Danish readings', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        language: Language.english,
      );

      expect(find.text('Please select'), findsNothing);
      expect(fixture.heading, 'Hvem er en addict?');
    });

    testWidgets('readings that cannot be read', (tester) async {
      await _Fixture.open(
        tester: tester,
        language: Language.english,
        readings: _Readings.unreadable,
      );

      expect(find.text('The readings could not be loaded.'), findsOneWidget);
    });
  });
}

enum _Readings { bundled, unreadable }

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  static const Key _select = Key('readings-select');

  final WidgetTester _tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    Language language = Language.danish,
    _Readings readings = _Readings.bundled,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.readings.outcome = switch (readings) {
      _Readings.bundled =>
        await tester
            .runAsync(
              () => AssetReadings(bundle: RepoAssetBundle.locate()).load(),
            )
            .then(
              (loaded) =>
                  loaded ??
                  const Err(error: UnavailableFailure(what: 'readings')),
            ),
      _Readings.unreadable => const Err(
        error: UnavailableFailure(what: 'missing'),
      ),
    };
    await pumpFeature(
      tester: tester,
      harness: harness,
      language: language,
      child: goldenFrame(
        child: const SizedBox(height: 900, child: ReadingsBody()),
      ),
    );
    return _Fixture._(tester: tester);
  }

  String get heading =>
      _tester.widget<Text>(find.byKey(const Key('reading-heading'))).data ?? '';

  String get selected => _tester.widget<NaSelectRow>(find.byKey(_select)).value;

  Color get background => _tester
      .widget<ColoredBox>(find.byKey(const Key('readings-background')))
      .color;

  Decoration get cardDecoration => _tester
      .widget<DecoratedBox>(find.byKey(const Key('reading-card')))
      .decoration;

  Future<void> openSelector() async {
    await _tester.tap(find.byKey(_select));
    await _tester.pumpAndSettle();
  }

  Future<void> pick({required ReadingTitle title}) async {
    await openSelector();
    await _tester.tap(find.text(title.text).last);
    await _tester.pumpAndSettle();
  }

  Future<void> cancel() async {
    await _tester.tap(find.text('Annuller').last);
    await _tester.pumpAndSettle();
  }
}
