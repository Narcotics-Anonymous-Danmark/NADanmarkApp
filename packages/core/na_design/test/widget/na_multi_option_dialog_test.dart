@Tags(['widget'])
library;

import 'dart:ui' show CheckedState;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('opening', () {
    testWidgets('starts with the selected options checked', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(
        fixture.checkedStateOf(option: const NaLabel('Pære')),
        CheckedState.isTrue,
      );
    });

    testWidgets('starts with the other options unchecked', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(
        fixture.checkedStateOf(option: const NaLabel('Æble')),
        CheckedState.isFalse,
      );
    });
  });

  group('the sheet', () {
    testWidgets('looks right and is accessible', (tester) async {
      await tester.pumpWidget(
        NaTheme(
          data: NaThemeData.light(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: goldenFrame(
              child: NaMultiOptionSheet<_Fruit>(
                title: const NaLabel('Frugt'),
                options: _fruitOptions,
                selected: const {_Fruit.pear},
                cancelLabel: const NaLabel('Annuller'),
                confirmLabel: const NaLabel('OK'),
                onConfirmed: (values) {},
                onCancelled: () {},
              ),
            ),
          ),
        ),
      );

      await expectGolden(finder: goldenTarget, name: 'multi_option_sheet');
      await expectAccessible(tester);
    });
  });

  group('confirming', () {
    testWidgets('OK returns every checked option', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.toggle(option: const NaLabel('Æble'));
      await fixture.toggle(option: const NaLabel('Pære'));
      await fixture.toggle(option: const NaLabel('Blomme'));
      await fixture.confirm();

      expect(fixture.confirmed, {_Fruit.apple, _Fruit.plum});
    });

    testWidgets('OK with nothing checked returns an empty set', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.toggle(option: const NaLabel('Pære'));
      await fixture.confirm();

      expect(fixture.confirmed, isEmpty);
    });
  });

  group('cancelling', () {
    testWidgets('Cancel discards the changes', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.toggle(option: const NaLabel('Æble'));
      await fixture.cancel();

      expect(fixture.choice, isA<NaOptionsCancelled<_Fruit>>());
    });

    testWidgets('tapping outside cancels', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tapOutside();

      expect(fixture.choice, isA<NaOptionsCancelled<_Fruit>>());
    });
  });
}

enum _Fruit { apple, pear, plum }

const List<NaMultiOption<_Fruit>> _fruitOptions = [
  NaMultiOption(value: _Fruit.apple, label: NaLabel('Æble')),
  NaMultiOption(value: _Fruit.pear, label: NaLabel('Pære')),
  NaMultiOption(value: _Fruit.plum, label: NaLabel('Blomme')),
];

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required List<NaMultiChoice<_Fruit>> choices,
  }) : _tester = tester,
       _choices = choices;

  static const Key _open = Key('open');

  final WidgetTester _tester;
  final List<NaMultiChoice<_Fruit>> _choices;

  static Future<_Fixture> open({required WidgetTester tester}) async {
    final choices = <NaMultiChoice<_Fruit>>[];
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: WidgetsApp(
          color: const Color(0xFF000000),
          onGenerateRoute: (settings) => PageRouteBuilder<void>(
            settings: settings,
            pageBuilder: (context, animation, secondaryAnimation) => Center(
              child: GestureDetector(
                key: _open,
                behavior: HitTestBehavior.opaque,
                onTap: () async => choices.add(
                  await showNaMultiOptionDialog<_Fruit>(
                    context: context,
                    title: const NaLabel('Frugt'),
                    options: _fruitOptions,
                    selected: const {_Fruit.pear},
                    cancelLabel: const NaLabel('Annuller'),
                    confirmLabel: const NaLabel('OK'),
                  ),
                ),
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();
    return _Fixture._(tester: tester, choices: choices);
  }

  NaMultiChoice<_Fruit> get choice => _choices.single;

  Set<_Fruit> get confirmed => switch (choice) {
    NaOptionsConfirmed(:final values) => values,
    NaOptionsCancelled() => fail('the sheet was cancelled'),
  };

  CheckedState checkedStateOf({required NaLabel option}) => _tester
      .getSemantics(find.byKey(Key('na-multi-option-${option.value}')))
      .flagsCollection
      .isChecked;

  Future<void> toggle({required NaLabel option}) async {
    await _tester.tap(find.text(option.value));
    await _tester.pump();
  }

  Future<void> confirm() async {
    await _tester.tap(find.byKey(const Key('na-multi-option-confirm')));
    await _tester.pumpAndSettle();
  }

  Future<void> cancel() async {
    await _tester.tap(find.byKey(const Key('na-multi-option-cancel')));
    await _tester.pumpAndSettle();
  }

  Future<void> tapOutside() async {
    await _tester.tapAt(const Offset(5, 5));
    await _tester.pumpAndSettle();
  }
}
