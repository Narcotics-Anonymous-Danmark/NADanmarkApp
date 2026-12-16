@Tags(['widget'])
library;

import 'package:feature_jft/feature_jft.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('goldens', () {
    testWidgets('the daily text page', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        jft: _Jft.available,
        child: goldenFrame(
          child: const SizedBox(height: 600, child: JftBody()),
        ),
      );

      await expectGolden(finder: goldenTarget, name: 'jft_page');
      await fixture.expectGuidelinesMet();
    });

    testWidgets('the daily text error state', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        jft: _Jft.unavailable,
        child: goldenFrame(
          child: const SizedBox(height: 200, child: JftBody()),
        ),
      );

      await expectGolden(finder: goldenTarget, name: 'jft_error');
      await fixture.expectGuidelinesMet();
    });

    testWidgets('the home preview card', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        jft: _Jft.available,
        child: goldenFrame(child: JftPreviewCard(onTap: () {})),
      );

      await expectGolden(finder: goldenTarget, name: 'jft_preview_card');
      await fixture.expectGuidelinesMet();
    });
  });
}

enum _Jft { available, unavailable }

final class _Fixture {
  const _Fixture._({required WidgetTester tester}) : _tester = tester;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Jft jft,
    required Widget child,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    switch (jft) {
      case _Jft.available:
        break;
      case _Jft.unavailable:
        harness.jft.outcome = const Err(error: UnavailableFailure(what: 'jft'));
    }
    await harness.read(jftControllerProvider.notifier).load();
    await pumpFeature(tester: tester, harness: harness, child: child);
    return _Fixture._(tester: tester);
  }

  final WidgetTester _tester;

  Future<void> expectGuidelinesMet() => expectAccessible(_tester);
}
