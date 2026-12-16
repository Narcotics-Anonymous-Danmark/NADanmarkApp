import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show fail;
import 'package:na_app/app/na_danmark_app.dart';
import 'package:na_app/app/na_router.dart';
import 'package:na_app/composition/app_startup.dart';
import 'package:na_app/composition/production_overrides.dart';
import 'package:na_testing/na_testing.dart';
import 'package:patrol/patrol.dart';
import 'support/patrol_scenario.dart';

void main() {
  patrolDeviceScenario(
    'events: home shows the event cards, a card opens the events page, a row '
    'opens the event in the in-app browser and back returns to the list',
    ($) async {
      final app = await _Fixture.open(tester: $);

      await app.openFirstHomeEventCard();
      await app.openEventInBrowser();
      await app.leaveBrowser();

      await app.expectEventsList();
    },
  );
}

final class _Fixture {
  const _Fixture._({required PatrolIntegrationTester tester})
    : _patrol = tester;

  static const EventSlug _kokna = EventSlug('kokna-31');
  static const String _chromePackage = 'com.android.chrome';

  static final Selector _browser = Selector(pkg: _chromePackage);

  final PatrolIntegrationTester _patrol;

  static Future<_Fixture> open({
    required PatrolIntegrationTester tester,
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
    return _Fixture._(tester: tester);
  }

  PatrolFinder get _row => _patrol(Key('event-row-${_kokna.page}'));

  Future<void> openFirstHomeEventCard() async {
    await _patrol(const Key('home-event-card-0')).scrollTo();
    await _patrol(const Key('home-event-card-0')).tap();
    await _row.waitUntilVisible();
  }

  Future<void> openEventInBrowser() async {
    await _row.tap(settlePolicy: SettlePolicy.noSettle);
    await _patrol.pump(const Duration(seconds: 3));
  }

  Future<void> leaveBrowser() async {
    for (final _ in const ['first', 'second', 'third']) {
      await _patrol.platform.action(
        android: _patrol.platform.android.pressBack,
      );
      await _patrol.pump(const Duration(seconds: 2));
      if (await _browserViewCount() == 0) {
        return;
      }
    }
    fail('the in-app browser did not close');
  }

  Future<int> _browserViewCount() => _patrol.platform.action.mobile(
    android: () async => (await _patrol.platform.android.getNativeViews(
      _browser.android,
    )).roots.length,
    ios: () async => (await _patrol.platform.ios.getNativeViews(
      _browser.ios,
    )).roots.length,
  );

  Future<void> expectEventsList() async {
    await _patrol.pumpAndSettle();
    await _row.waitUntilVisible();
    if (!_patrol(const Key('events-list')).exists) {
      fail('the events list is not shown after returning from the browser');
    }
  }
}
