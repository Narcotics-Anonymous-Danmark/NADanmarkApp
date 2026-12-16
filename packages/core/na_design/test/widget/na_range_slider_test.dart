@Tags(['widget'])
library;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';

void main() {
  group('semantics actions', () {
    testWidgets('move each thumb by one hour', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.increase(thumb: _Thumb.lower);
      await fixture.decrease(thumb: _Thumb.upper);

      expect(fixture.changes, const [
        NaRangeValues(lower: 1, upper: 23),
        NaRangeValues(lower: 1, upper: 22),
      ]);
    });

    testWidgets('describe the moved thumb', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.increase(thumb: _Thumb.lower);

      expect(
        fixture.semanticsOf(thumb: _Thumb.lower),
        matchesSemantics(
          label: 'Tidligste starttid',
          value: '1',
          increasedValue: '2',
          decreasedValue: '0',
          isSlider: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
    });

    testWidgets('thumbs stop at the ends and never cross', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        values: const NaRangeValues(lower: 5, upper: 5),
      );

      await fixture.increase(thumb: _Thumb.lower);
      await fixture.decrease(thumb: _Thumb.upper);

      expect(fixture.changes, isEmpty);
    });
  });

  group('pointer input', () {
    testWidgets('a drag moves the nearest thumb', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.drag(from: const _Hour(23), to: const _Hour(20));

      expect(fixture.changes.last, const NaRangeValues(lower: 0, upper: 20));
    });

    testWidgets('a tap moves the nearest thumb to the tapped hour', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.tap(hour: const _Hour(6));

      expect(fixture.changes.single, const NaRangeValues(lower: 6, upper: 23));
    });
  });

  group('parent values', () {
    testWidgets('new values from the parent replace the local ones', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.rebuild(values: const NaRangeValues(lower: 18, upper: 20));

      expect(
        fixture.semanticsOf(thumb: _Thumb.upper),
        matchesSemantics(
          label: 'Seneste starttid',
          value: '20',
          increasedValue: '21',
          decreasedValue: '19',
          isSlider: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
    });
  });

  group('NaRangeValues', () {
    test('describe themselves', () {
      expect(const NaRangeValues(lower: 1, upper: 2).toString(), '1-2');
    });

    test('hash by value', () {
      expect(
        const NaRangeValues(lower: 1, upper: 2).hashCode,
        const NaRangeValues(lower: 1, upper: 2).hashCode,
      );
    });
  });
}

extension type const _Hour(int value) {}

enum _Thumb {
  lower(label: NaLabel('Tidligste starttid')),
  upper(label: NaLabel('Seneste starttid'))
  ;

  const _Thumb({required this.label});

  final NaLabel label;
}

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required List<NaRangeValues> changes,
  }) : _tester = tester,
       _changes = changes;

  final WidgetTester _tester;
  final List<NaRangeValues> _changes;

  static Future<_Fixture> open({
    required WidgetTester tester,
    NaRangeValues values = const NaRangeValues(lower: 0, upper: 23),
  }) async {
    final fixture = _Fixture._(tester: tester, changes: []);
    await fixture.rebuild(values: values);
    return fixture;
  }

  List<NaRangeValues> get changes => _changes;

  SemanticsNode semanticsOf({required _Thumb thumb}) =>
      find.semantics.byLabel(thumb.label.value).evaluate().single;

  Future<void> rebuild({required NaRangeValues values}) => _tester.pumpWidget(
    NaTheme(
      data: NaThemeData.light(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 256,
            child: NaRangeSlider(
              values: values,
              min: 0,
              max: 23,
              lowerLabel: _Thumb.lower.label.value,
              upperLabel: _Thumb.upper.label.value,
              onChanged: _changes.add,
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> increase({required _Thumb thumb}) async {
    _tester.semantics.increase(find.semantics.byLabel(thumb.label.value));
    await _tester.pump();
  }

  Future<void> decrease({required _Thumb thumb}) async {
    _tester.semantics.decrease(find.semantics.byLabel(thumb.label.value));
    await _tester.pump();
  }

  Future<void> drag({required _Hour from, required _Hour to}) async {
    final gesture = await _tester.startGesture(_offsetOf(hour: from));
    await gesture.moveTo(_offsetOf(hour: to));
    await gesture.up();
    await _tester.pump();
  }

  Future<void> tap({required _Hour hour}) async {
    await _tester.tapAt(_offsetOf(hour: hour));
    await _tester.pump();
  }

  Offset _offsetOf({required _Hour hour}) {
    final rect = _tester.getRect(find.byType(NaRangeSlider));
    const radius = NaRangeSlider.thumbRadius;
    return Offset(
      rect.left + radius + (rect.width - radius * 2) * hour.value / 23,
      rect.center.dy,
    );
  }
}
