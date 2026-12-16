import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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
    'audiobooks: play a chapter of Basic Text, close it, pick a group reading',
    ($) async {
      final app = await _Fixture.open(tester: $);

      await app.openMenu(item: const Key('menu-audiobooks'));
      await app.playFirstBasicTextChapter();
      app.expectRouteButtons();
      await app.closePlayerAndGoBack();
      await app.openMenu(item: const Key('menu-groupReadings'));
      await app.selectReading(title: const _ReadingTitle(_bedring));

      app.expectReadingHeading(title: const _ReadingTitle(_bedring));
    },
  );
}

const _bedring = 'Vi kommer i bedring';

extension type const _ReadingTitle(String value) {}

final class _Fixture {
  const _Fixture._({required PatrolIntegrationTester tester})
    : _patrol = tester;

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

  Future<void> openMenu({required Key item}) async {
    await _patrol(const Key('menu-button')).tap();
    await _patrol(item).tap();
  }

  Future<void> playFirstBasicTextChapter() async {
    await _patrol(const Key('audiobook-row-basic-text')).tap();
    await _patrol(
      const Key('book-chapter-0'),
    ).tap(settlePolicy: SettlePolicy.noSettle);
    if (await _patrol.platform.mobile.isPermissionDialogVisible(
      timeout: const Duration(seconds: 10),
    )) {
      await _patrol.platform.mobile.grantPermissionWhenInUse();
    }
    await _patrol(const Key('docked-player')).waitUntilVisible();
    await _patrol(const Key('book-continue-header')).waitUntilVisible();
  }

  void expectRouteButtons() {
    final googleCast = _patrol(const Key('player-google-cast')).exists;
    final airPlay = _patrol(const Key('player-airplay')).exists;
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        if (!googleCast || !airPlay) {
          fail('iOS shows the Google Cast and AirPlay buttons');
        }
      case TargetPlatform.android ||
          TargetPlatform.fuchsia ||
          TargetPlatform.linux ||
          TargetPlatform.macOS ||
          TargetPlatform.windows:
        if (airPlay) {
          fail('Android shows no AirPlay button');
        }
    }
  }

  Future<void> closePlayerAndGoBack() async {
    await _patrol(
      const Key('player-close'),
    ).tap(settlePolicy: SettlePolicy.noSettle);
    await _patrol.pumpAndSettle();
    await _patrol(const Key('back-button')).tap();
    await _patrol(const Key('audiobook-row-basic-text')).waitUntilVisible();
  }

  Future<void> selectReading({required _ReadingTitle title}) async {
    await _patrol(const Key('readings-select')).tap();
    await _patrol(title.value).tap();
    await _patrol(const Key('reading-heading')).waitUntilVisible();
  }

  void expectReadingHeading({required _ReadingTitle title}) {
    if (_patrol(const Key('reading-heading')).text != title.value) {
      fail('the selected reading is not shown');
    }
  }
}
