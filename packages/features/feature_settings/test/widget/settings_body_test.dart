@Tags(['widget'])
library;

import 'package:feature_settings/feature_settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('current values', () {
    testWidgets('shows the language', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.valueOf(row: _Row.language), 'Dansk');
    });

    testWidgets('shows the first day of the week', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.valueOf(row: _Row.firstDay), 'Mandag');
    });

    testWidgets('shows the unit order', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.valueOf(row: _Row.unitOrder), 'år - måneder - dage');
    });

    testWidgets('shows the search radius', (tester) async {
      await _Fixture.open(tester: tester);

      expect(find.text('Standard søgeradius = 15 km'), findsOneWidget);
    });
  });

  group('picking an option', () {
    testWidgets('persists the first day of the week', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.choose(row: _Row.firstDay, option: const NaLabel('Søndag'));

      expect(fixture.stored['firstday'], 'su');
    });

    testWidgets('persists the unit order', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.choose(
        row: _Row.unitOrder,
        option: const NaLabel('dage - måneder - år'),
      );

      expect(fixture.stored['cleanTimeUnitSort'], 'dmy');
    });

    testWidgets('persists the language', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.choose(
        row: _Row.language,
        option: const NaLabel('Engelsk'),
      );

      expect(fixture.stored['language'], 'en');
    });

    testWidgets('cancel does not persist', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openThenCancel(row: _Row.unitOrder);

      expect(fixture.stored['cleanTimeUnitSort'], 'ymd');
    });
  });

  group('search radius slider', () {
    testWidgets('dragging updates the caption without persisting', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.dragSliderToEnd();

      expect(find.text('Standard søgeradius = 50 km'), findsOneWidget);
      expect(fixture.stored['searchRange'], '15');
    });

    testWidgets('releasing persists the radius', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      final gesture = await fixture.dragSliderToEnd();

      await fixture.release(gesture: gesture);

      expect(fixture.stored['searchRange'], '50');
    });
  });
}

enum _Row {
  language(key: Key('settings-language')),
  firstDay(key: Key('settings-first-day')),
  unitOrder(key: Key('settings-unit-order'))
  ;

  const _Row({required this.key});

  final Key key;
}

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  static const Key _slider = Key('settings-search-range-slider');

  final WidgetTester _tester;
  final TestContainer _harness;

  static Future<_Fixture> open({required WidgetTester tester}) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    await harness.read(settingsControllerProvider.notifier).load();
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: const SettingsBody(),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  Map<String, String> get stored => _harness.storage.snapshot;

  String valueOf({required _Row row}) =>
      _tester.widget<NaListRow>(find.byKey(row.key)).value;

  Future<void> choose({required _Row row, required NaLabel option}) async {
    await _tester.tap(find.byKey(row.key));
    await _tester.pumpAndSettle();
    await _tester.tap(find.text(option.value).last);
    await _tester.pumpAndSettle();
  }

  Future<void> openThenCancel({required _Row row}) async {
    await _tester.tap(find.byKey(row.key));
    await _tester.pumpAndSettle();
    await _tester.tap(find.text('Annuller'));
    await _tester.pumpAndSettle();
  }

  Future<TestGesture> dragSliderToEnd() async {
    final rect = _tester.getRect(find.byKey(_slider));
    final gesture = await _tester.startGesture(
      Offset(rect.left + 12, rect.center.dy),
    );
    await gesture.moveTo(Offset(rect.right - 12, rect.center.dy));
    await _tester.pump();
    return gesture;
  }

  Future<void> release({required TestGesture gesture}) async {
    await gesture.up();
    await _tester.pumpAndSettle();
  }
}
