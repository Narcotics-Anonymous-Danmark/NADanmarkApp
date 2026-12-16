import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show fail;
import 'package:na_app/app/na_danmark_app.dart';
import 'package:na_app/app/na_router.dart';
import 'package:na_app/composition/app_startup.dart';
import 'package:na_app/composition/production_overrides.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:patrol/patrol.dart';
import 'package:patrol_finders/patrol_finders.dart' show PatrolTester;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'support/patrol_scenario.dart';

void main() {
  patrolScenario('the app launches and shows the home title', ($) async {
    final app = await _Fixture.open(tester: $);

    await app.waitForWelcomeTitle();
  });
}

final class _Fixture {
  const _Fixture._({required PatrolTester tester}) : _patrol = tester;

  final PatrolTester _patrol;

  static Future<_Fixture> open({required PatrolTester tester}) async {
    switch (tester) {
      case PatrolIntegrationTester():
        break;
      case PatrolTester():
        _mockPlatform();
    }
    final started = await tester.tester.runAsync(() async {
      final built = ProviderContainer(overrides: await productionOverrides());
      await AppStartup(container: built).run();
      return built;
    });
    final container = switch (started) {
      final ProviderContainer ready => ready,
      null => fail('the app did not start'),
    };
    await tester.pumpWidgetAndSettle(
      UncontrolledProviderScope(
        container: container,
        child: NaDanmarkApp(router: createRouter(initialLocation: homePath)),
      ),
    );
    return _Fixture._(tester: tester);
  }

  static void _mockPlatform() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    PackageInfo.setMockInitialValues(
      appName: 'NA Danmark',
      packageName: 'dk.nadanmark.app',
      version: '2.0.0',
      buildNumber: '1120000001',
      buildSignature: '',
    );
  }

  Future<void> waitForWelcomeTitle() async {
    await _patrol(const Key('welcome-title')).waitUntilVisible();
  }
}
