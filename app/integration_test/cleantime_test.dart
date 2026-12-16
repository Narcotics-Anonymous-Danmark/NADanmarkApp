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
    'cleantime: grant notifications, add a profile, pick a date, see the '
    'cards',
    ($) async {
      final app = await _Fixture.open(tester: $);

      await app.openCleantime();
      await app.addProfile(name: const _ProfileName('Anna'));
      await app.pickADate();

      await app.waitForTheCards();
    },
  );
}

extension type const _ProfileName(String value) {}

final class _Fixture {
  const _Fixture._({
    required PatrolTester tester,
    required Future<void> Function() answerPermission,
  }) : _patrol = tester,
       _answerPermission = answerPermission;

  final PatrolTester _patrol;
  final Future<void> Function() _answerPermission;

  static Future<_Fixture> open({required PatrolTester tester}) =>
      switch (tester) {
        final PatrolIntegrationTester device => _openOnDevice(tester: device),
        PatrolTester() => _openWithMockedPlatform(tester: tester),
      };

  static Future<_Fixture> _openOnDevice({
    required PatrolIntegrationTester tester,
  }) => _open(
    tester: tester,
    answerPermission: () async {
      if (await tester.platform.mobile.isPermissionDialogVisible(
        timeout: const Duration(seconds: 10),
      )) {
        await tester.platform.mobile.grantPermissionWhenInUse();
      }
    },
  );

  static Future<_Fixture> _openWithMockedPlatform({
    required PatrolTester tester,
  }) {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    PackageInfo.setMockInitialValues(
      appName: 'NA Danmark',
      packageName: 'dk.nadanmark.app',
      version: '2.0.0',
      buildNumber: '1120000001',
      buildSignature: '',
    );
    return _open(tester: tester, answerPermission: () async {});
  }

  static Future<_Fixture> _open({
    required PatrolTester tester,
    required Future<void> Function() answerPermission,
  }) async {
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
    return _Fixture._(tester: tester, answerPermission: answerPermission);
  }

  Future<void> openCleantime() async {
    await _patrol(const Key('menu-button')).tap();
    await _patrol(const Key('menu-cleantime')).tap();
    await _answerPermission();
    await _patrol(const Key('cleantime-profile-selector')).waitUntilVisible();
  }

  Future<void> addProfile({required _ProfileName name}) async {
    await _patrol(const Key('cleantime-add-profile')).tap();
    await _patrol(EditableText).enterText(name.value);
    await _patrol(const Key('na-dialog-confirm')).tap();
    await _patrol(name.value).waitUntilVisible();
  }

  Future<void> pickADate() async {
    await _patrol(const Key('cleantime-date-field')).tap();
    await _patrol.tester.drag(
      _patrol(const Key('na-date-wheel-year')).finder,
      const Offset(0, NaDatePicker.itemExtent),
    );
    await _patrol.pumpAndSettle();
    await _patrol(const Key('na-dialog-confirm')).tap();
  }

  Future<void> waitForTheCards() async {
    await _patrol(const Key('cleantime-cleanday')).waitUntilVisible();
    await _patrol(const Key('cleantime-group-3')).scrollTo();
  }
}
