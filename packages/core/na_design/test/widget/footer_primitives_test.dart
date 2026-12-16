@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('the footer bar', () {
    testWidgets('with a button and a slider with ends', (tester) async {
      await _Fixture.openFooterBar(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'footer_bar_slider_ends');
      await expectAccessible(tester);
    });
  });

  group('the slider with ends', () {
    testWidgets('shows both end labels', (tester) async {
      await _Fixture.openSlider(tester: tester);

      expect(find.text('5 km'), findsOneWidget);
      expect(find.text('50 km'), findsOneWidget);
    });

    testWidgets('shows its value', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      expect(fixture.sliderValue, 15);
    });

    testWidgets('reports the changed value', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      await fixture.tapNearTheMaxEnd();

      expect(fixture.changes.last, const SliderValue(50));
    });

    testWidgets('reports the value at the end of a change', (tester) async {
      final fixture = await _Fixture.openSlider(tester: tester);

      await fixture.tapNearTheMaxEnd();

      expect(fixture.ends.last, const SliderValue(50));
    });
  });

  group('the page frame', () {
    testWidgets('draws the footer above the bottom inset', (tester) async {
      final fixture = await _Fixture.openPageFrame(tester: tester);

      expect(fixture.footer.bottom, fixture.frame.bottom - 30);
    });

    testWidgets('pads the footer content above the safe area', (tester) async {
      final fixture = await _Fixture.openPageFrame(tester: tester);

      expect(
        fixture.footerContent.bottom,
        fixture.footer.bottom - Space.sm - 20,
      );
    });

    testWidgets('draws the footer below the body', (tester) async {
      final fixture = await _Fixture.openPageFrame(tester: tester);

      expect(fixture.content.top, lessThan(fixture.footer.top));
    });
  });
}

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required List<SliderValue> changes,
    required List<SliderValue> ends,
  }) : _tester = tester,
       _changes = changes,
       _ends = ends;

  static const Key _slider = Key('slider');
  static const Key _content = Key('content');
  static const Key _footerContent = Key('footer-content');

  final WidgetTester _tester;
  final List<SliderValue> _changes;
  final List<SliderValue> _ends;

  static Future<_Fixture> openFooterBar({required WidgetTester tester}) {
    final changes = <SliderValue>[];
    final ends = <SliderValue>[];
    return _open(
      tester: tester,
      changes: changes,
      ends: ends,
      child: goldenFrame(
        child: NaFooterBar(
          children: [
            NaButton(label: 'Møder i nærheden', onPressed: () {}),
            NaSliderWithEnds(
              sliderKey: _slider,
              value: const SliderValue(15),
              min: const SliderValue(5),
              max: const SliderValue(50),
              label: const NaLabel('Søgeradius'),
              minLabel: const NaLabel('5 km'),
              maxLabel: const NaLabel('50 km'),
              onChanged: changes.add,
              onChangeEnd: ends.add,
            ),
          ],
        ),
      ),
    );
  }

  static Future<_Fixture> openSlider({required WidgetTester tester}) {
    final changes = <SliderValue>[];
    final ends = <SliderValue>[];
    return _open(
      tester: tester,
      changes: changes,
      ends: ends,
      child: SizedBox(
        width: 300,
        child: NaSliderWithEnds(
          sliderKey: _slider,
          value: const SliderValue(15),
          min: const SliderValue(5),
          max: const SliderValue(50),
          label: const NaLabel('Radius'),
          minLabel: const NaLabel('5 km'),
          maxLabel: const NaLabel('50 km'),
          onChanged: changes.add,
          onChangeEnd: ends.add,
        ),
      ),
    );
  }

  static Future<_Fixture> openPageFrame({required WidgetTester tester}) =>
      _open(
        tester: tester,
        changes: [],
        ends: [],
        child: const MediaQuery(
          data: MediaQueryData(
            size: Size(400, 800),
            padding: EdgeInsets.only(bottom: 20),
          ),
          child: NaPageFrame(
            header: SizedBox(height: 50),
            body: NaScrollBody(
              children: [SizedBox(key: _content, height: 10)],
            ),
            footer: NaFooterBar(
              children: [SizedBox(key: _footerContent, height: 40)],
            ),
            bottomInset: 30,
          ),
        ),
      );

  static Future<_Fixture> _open({
    required WidgetTester tester,
    required List<SliderValue> changes,
    required List<SliderValue> ends,
    required Widget child,
  }) async {
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: child,
        ),
      ),
    );
    return _Fixture._(tester: tester, changes: changes, ends: ends);
  }

  List<SliderValue> get changes => _changes;

  List<SliderValue> get ends => _ends;

  int get sliderValue => _tester.widget<NaSlider>(find.byKey(_slider)).value;

  Rect get footer => _tester.getRect(find.byType(NaFooterBar));

  Rect get footerContent => _tester.getRect(find.byKey(_footerContent));

  Rect get frame => _tester.getRect(find.byType(NaPageFrame));

  Rect get content => _tester.getRect(find.byKey(_content));

  Future<void> tapNearTheMaxEnd() async {
    final rect = _tester.getRect(find.byKey(_slider));
    await _tester.tapAt(Offset(rect.right - 13, rect.center.dy));
    await _tester.pumpAndSettle();
  }
}
