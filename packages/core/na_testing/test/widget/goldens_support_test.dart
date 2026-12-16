@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('goldens', () {
    testWidgets('the bundled fonts render text and icons in a golden', (
      tester,
    ) async {
      await _Fixture.open(tester: tester, sample: _Sample.fonts);

      await expectGolden(finder: goldenTarget, name: 'fonts_sample');
    });
  });

  group('accessibility', () {
    testWidgets('an accessible widget meets the guidelines', (tester) async {
      await _Fixture.open(tester: tester, sample: _Sample.button);

      await expectAccessible(tester);
    });

    testWidgets('a tiny unlabelled tap target fails the guidelines', (
      tester,
    ) async {
      await _Fixture.open(tester: tester, sample: _Sample.tinyTarget);

      await expectLater(expectAccessible(tester), throwsA(isA<TestFailure>()));
    });
  });
}

enum _Sample { fonts, button, tinyTarget }

final class _Fixture {
  const _Fixture._();

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Sample sample,
  }) async {
    await tester.pumpWidget(
      NaTheme(
        data: NaThemeData.light(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: switch (sample) {
            _Sample.fonts => const _FontsSample(),
            _Sample.button => Center(
              child: NaButton(label: 'Prøv igen', onPressed: () {}),
            ),
            _Sample.tinyTarget => Center(
              child: GestureDetector(
                onTap: () {},
                child: const SizedBox(width: 10, height: 10),
              ),
            ),
          },
        ),
      ),
    );
    return const _Fixture._();
  }
}

final class _FontsSample extends StatelessWidget {
  const _FontsSample();

  @override
  Widget build(BuildContext context) => goldenFrame(
    width: 200,
    child: ColoredBox(
      color: NaColors.light.surface,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            const Icon(NaIcons.mapPin, size: 24),
            const SizedBox(width: 8),
            Text('Åben Møde', style: NaThemeData.light().typography.body),
          ],
        ),
      ),
    ),
  );
}
