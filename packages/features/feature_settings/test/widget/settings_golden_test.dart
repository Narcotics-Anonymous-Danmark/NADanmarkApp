@Tags(['widget'])
library;

import 'package:feature_settings/feature_settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('golden', () {
    testWidgets('the settings page', (tester) async {
      await _Fixture.open(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'settings_page');
      await expectAccessible(tester);
    });
  });
}

final class _Fixture {
  const _Fixture._();

  static Future<_Fixture> open({required WidgetTester tester}) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    await harness.read(settingsControllerProvider.notifier).load();
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(
        child: const SizedBox(height: 420, child: SettingsBody()),
      ),
    );
    return const _Fixture._();
  }
}
