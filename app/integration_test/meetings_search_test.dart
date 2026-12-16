import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show fail;
import 'package:na_app/app/na_danmark_app.dart';
import 'package:na_app/app/na_router.dart';
import 'package:na_app/composition/app_startup.dart';
import 'package:na_app/composition/production_overrides.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:patrol/patrol.dart';
import 'package:patrol_finders/patrol_finders.dart' show PatrolTester;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'support/patrol_scenario.dart';

void main() {
  patrolScenario(
    'meetings: open a municipality, expand a day and read the formats',
    ($) async {
      final app = await _Fixture.open(tester: $);

      await app.openVarde();
      await app.readTheSundayFormats();
      await app.goBack();

      await app.waitForVarde();
    },
  );
}

final class _Fixture {
  const _Fixture._({required PatrolTester tester}) : _patrol = tester;

  static const Key _varde = Key('municipality-row-Varde');

  final PatrolTester _patrol;

  static Future<_Fixture> open({required PatrolTester tester}) async {
    switch (tester) {
      case PatrolIntegrationTester():
        break;
      case PatrolTester():
        _mockPlatform();
    }
    final started = await tester.tester.runAsync(() async {
      final built = ProviderContainer(
        overrides: [
          ...await platformOverrides(),
          ...networkOverrides(
            bmlt: Dio()..httpClientAdapter = BmltServerMimic(),
            wordpress: Dio()..httpClientAdapter = WordPressMimic(),
          ),
        ],
      );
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

  Future<void> openVarde() async {
    await _patrol(const Key('menu-button')).tap();
    await _patrol(const Key('menu-meetings')).tap();
    await _patrol(_varde)
        .scrollTo(
          view: _patrol(NaPageFrame).$(Scrollable),
          step: 400,
          maxScrolls: 60,
        )
        .tap();
  }

  Future<void> readTheSundayFormats() async {
    await _patrol(const Key('meeting-section-sunday')).tap();
    await _patrol(const Key('meeting-card-115')).waitUntilVisible();
    await _patrol(const Key('meeting-formats-115')).tap();
    await _patrol(const Key('formats-popover')).waitUntilVisible();
    await _patrol(const Key('formats-popover-close')).tap();
  }

  Future<void> goBack() async {
    await _patrol(const Key('back-button')).tap();
  }

  Future<void> waitForVarde() async {
    await _patrol(_varde).waitUntilExists();
  }
}
