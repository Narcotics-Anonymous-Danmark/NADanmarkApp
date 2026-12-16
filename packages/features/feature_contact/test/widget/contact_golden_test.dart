@Tags(['widget'])
library;

import 'package:feature_contact/feature_contact.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  testWidgets('the about page of an approved build', (tester) async {
    await _Fixture.open(tester: tester, build: _Build.approved);

    await expectGolden(finder: goldenTarget, name: 'contact_approved');
    await expectAccessible(tester);
  });

  testWidgets('the about page of a trial build', (tester) async {
    await _Fixture.open(tester: tester, build: _Build.trial);

    await expectGolden(finder: goldenTarget, name: 'contact_trial');
    await expectAccessible(tester);
  });
}

enum _Build { approved, trial }

final class _Fixture {
  _Fixture._();

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Build build,
  }) async {
    tester.view.physicalSize = const Size(1080, 4800);
    addTearDown(tester.view.resetPhysicalSize);
    final harness = TestContainer.build(
      appInfo: switch (build) {
        _Build.approved => anAppInfo(),
        _Build.trial => anAppInfo(
          approval: BuildApproval.trial,
          buildType: 'dev',
        ),
      },
    );
    addTearDown(harness.dispose);
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(
        child: const SizedBox(height: 1500, child: ContactBody()),
      ),
    );
    return _Fixture._();
  }
}
