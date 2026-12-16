import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show fail, find;
import 'package:na_app/app/na_danmark_app.dart';
import 'package:na_app/app/na_router.dart';
import 'package:na_app/composition/app_startup.dart';
import 'package:na_app/composition/production_overrides.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:patrol/patrol.dart';
import 'support/patrol_scenario.dart';

void main() {
  patrolDeviceScenario(
    'speaks: search, play a speak, see its length, scrub it, pause it from '
    'its row and close the player',
    ($) async {
      final app = await _Fixture.open(tester: $);

      await app.searchSpeaks(query: const _Query('sigi'));
      await app.playTheSpeak();
      final length = await app.waitForLength();
      await app.scrubToTheMiddle();
      app.expectPositionNearTheMiddle(length: length);
      await app.pauseFromTheRow();
      await app.closePlayer();

      app.expectPlayerGone();
    },
  );
}

const _playableSpeak =
    'https://www.nadanmark.dk/wp-content/uploads/2021/05/'
    '01.-Vores-Symbol-Forord-Til-Sjette-Udgave.mp3';

extension type const _Query(String value) {}

extension type const _ClockText(String value) {}

final class _Fixture {
  const _Fixture._({required PatrolIntegrationTester tester})
    : _patrol = tester;

  static const SpeakSlug _sigi = SpeakSlug('kokna-30-hovedspeak-sigi');
  static const Key _row = Key('speak-row-$_playableSpeak');
  static const Key _player = Key('docked-player');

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
            wordpress: Dio()
              ..httpClientAdapter = (WordPressMimic()
                ..serve(
                  language: SpeakLanguage.danish,
                  reply: SpeakGroups(
                    groups: _withPlayableSigi(groups: sampleDanishSpeaks),
                  ),
                )),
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

  static List<SpeakGroupDto> _withPlayableSigi({
    required List<SpeakGroupDto> groups,
  }) => [
    for (final group in groups)
      SpeakGroupDto(
        title: group.title,
        speaks: [
          for (final speak in group.speaks ?? const <SpeakEntryDto>[])
            speak.audioUrl == _sigi.url.value && speak.name == 'Hovedspeak Sigi'
                ? SpeakEntryDto(
                    name: speak.name,
                    location: speak.location,
                    year: speak.year,
                    audioUrl: _playableSpeak,
                  )
                : speak,
        ],
      ),
  ];

  static Duration _clockTime({required _ClockText text}) => text.value
      .split(':')
      .map(int.parse)
      .fold(Duration.zero, (sum, part) => sum * 60 + Duration(seconds: part));

  void expectPositionNearTheMiddle({required Duration length}) {
    final position = _clockTime(
      text: _ClockText(
        _patrol(const Key('na-scrubber-position')).text ?? '0:00',
      ),
    );
    if (position < length ~/ 2 - const Duration(seconds: 5)) {
      fail('scrubbing to the middle left the speak at $position of $length');
    }
  }

  void expectPlayerGone() {
    if (_patrol(_player).exists) {
      fail('the docked player is still shown after closing it');
    }
  }

  Future<void> searchSpeaks({required _Query query}) async {
    await _patrol(const Key('menu-button')).tap();
    await _patrol(const Key('menu-speaks')).tap();
    await _patrol(_row).waitUntilVisible();
    await _patrol(EditableText).enterText(query.value);
    await _patrol.pump(const Duration(milliseconds: 300));
    await _patrol.pumpAndSettle();
    await _patrol(const Key('speak-count')).waitUntilVisible();
  }

  Future<void> playTheSpeak() async {
    await _patrol(_row).tap(settlePolicy: SettlePolicy.noSettle);
    if (await _patrol.platform.mobile.isPermissionDialogVisible(
      timeout: const Duration(seconds: 10),
    )) {
      await _patrol.platform.mobile.grantPermissionWhenInUse();
    }
    await _patrol(_player).waitUntilVisible();
  }

  Future<Duration> waitForLength() async {
    for (var attempt = 0; attempt < 40; attempt += 1) {
      await _patrol.pump(const Duration(milliseconds: 500));
      final text = _patrol(const Key('na-scrubber-length')).text ?? '--:--';
      if (text != '--:--') {
        return _clockTime(text: _ClockText(text));
      }
    }
    return fail('the audio engine never reported the speak length');
  }

  Future<void> scrubToTheMiddle() async {
    await _patrol.tester.tapAt(
      _patrol.tester.getCenter(find.byKey(const Key('na-scrubber-track'))),
    );
    await _patrol.pump(const Duration(seconds: 2));
  }

  Future<void> pauseFromTheRow() async {
    await _patrol(_row).tap(settlePolicy: SettlePolicy.noSettle);
    await _patrol(const Key('speak-icon-play')).waitUntilVisible();
  }

  Future<void> closePlayer() async {
    await _patrol(
      const Key('player-close'),
    ).tap(settlePolicy: SettlePolicy.noSettle);
    await _patrol.pumpAndSettle();
  }
}
