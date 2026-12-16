@Tags(['widget'])
library;

import 'package:feature_cleantime/feature_cleantime.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadNaFonts);

  group('CleantimeBody', () {
    testWidgets('years, months and days first', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      expect(fixture.values, [
        '6 år',
        '4 måneder',
        '7 dage',
        '76 måneder',
        '7 dage',
        '2321 dage',
      ]);
      expect(find.byKey(const Key('cleantime-cleanday')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'cleantime_ymd');
      await expectAccessible(tester);
    });

    testWidgets('days first with the Cleanday card', (tester) async {
      final fixture = await _Fixture.openBody(
        tester: tester,
        stored: _Stored.cleanForAYearDaysFirst,
        language: Language.english,
        height: const _FrameHeight(1900),
      );

      expect(fixture.values.take(3), ['0 days', '0 months', '1 year']);
      expect(find.byKey(const Key('cleantime-cleanday')), findsOneWidget);
      expect(find.bySemanticsLabel('1 year key tag'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'cleantime_dmy_cleanday');
      await expectAccessible(tester);
    });
  });

  group('CleantimeBody header actions', () {
    testWidgets('add opens the name dialog', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      await fixture.tap(key: const Key('cleantime-add-profile'));

      expect(find.text('Ny profilnavn her'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'cleantime_add_dialog');
    });

    testWidgets('rename opens its dialog', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      await fixture.tap(key: const Key('cleantime-rename-profile'));

      expect(find.text('Omdøb profil'), findsOneWidget);
    });

    testWidgets('delete asks for confirmation', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      await fixture.tap(key: const Key('cleantime-delete-profile'));

      expect(find.text('Er du sikker?'), findsOneWidget);
    });

    testWidgets('the selector offers the profiles', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      await fixture.tap(key: const Key('cleantime-profile-selector'));

      expect(find.text('Vælg profil'), findsOneWidget);
    });

    testWidgets('the date field opens the date picker', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      await fixture.tap(key: const Key('cleantime-date-field'));

      expect(find.text('maj'), findsWidgets);
      await expectGolden(finder: goldenTarget, name: 'cleantime_date_picker');
    });

    testWidgets('cancelling the dialogs keeps the profile', (tester) async {
      final fixture = await _Fixture.openBody(tester: tester);

      await fixture.cancelEveryDialog();

      expect(fixture.stored['cleantimeProfiles'], contains('Anna'));
    });
  });

  group('CleantimeHomeCards', () {
    testWidgets('one card shows the breakdown without dots', (tester) async {
      await _Fixture.openHome(tester: tester);

      expect(find.text('6 år, 4 måneder, 7 dage'), findsOneWidget);
      expect(find.text('03. maj 2020'), findsOneWidget);
      expect(find.byKey(const Key('na-page-dots')), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'cleantime_home_card');
      await expectAccessible(tester);
    });

    testWidgets('the card opens the calculator', (tester) async {
      final fixture = await _Fixture.openHome(tester: tester);

      await fixture.tapCard();

      expect(fixture.taps, const CallCount(1));
    });

    testWidgets('two profiles show dots', (tester) async {
      await _Fixture.openHome(tester: tester, stored: _Stored.annaAndBo);

      expect(find.byKey(const Key('na-page-dots')), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'cleantime_home_two');
    });

    testWidgets('no profiles show nothing', (tester) async {
      await _Fixture.openHome(tester: tester, stored: _Stored.nothing);

      expect(find.byKey(const Key('home-cleantime-carousel')), findsNothing);
    });
  });
}

extension type const _FrameHeight(double pixels) {}

enum _Stored { nothing, anna, annaAndBo, cleanForAYearDaysFirst }

final class _Fixture {
  _Fixture._({required WidgetTester tester, required TestContainer harness})
    : _tester = tester,
      _harness = harness;

  static const Key _cancel = Key('na-dialog-cancel');

  final WidgetTester _tester;
  final TestContainer _harness;
  final TapRecorderMimic _taps = TapRecorderMimic();

  static Future<_Fixture> openBody({
    required WidgetTester tester,
    _Stored stored = _Stored.anna,
    Language language = Language.danish,
    _FrameHeight height = const _FrameHeight(1500),
  }) async {
    final fixture = _Fixture._(
      tester: tester,
      harness: _harnessWith(stored: stored),
    );
    await fixture._pump(
      language: language,
      height: height,
      child: const CleantimeBody(),
    );
    return fixture;
  }

  static Future<_Fixture> openHome({
    required WidgetTester tester,
    _Stored stored = _Stored.anna,
  }) async {
    final fixture = _Fixture._(
      tester: tester,
      harness: _harnessWith(stored: stored),
    );
    await fixture._pump(
      language: Language.danish,
      height: const _FrameHeight(260),
      child: ColoredBox(
        color: NaColors.light.primary,
        child: CleantimeHomeCards(onTap: fixture._taps.record),
      ),
    );
    return fixture;
  }

  static TestContainer _harnessWith({required _Stored stored}) =>
      cleantimeHarness(
        storedValues: switch (stored) {
          _Stored.nothing => const {},
          _Stored.anna => aStoredCleantimeProfiles(
            entries: [aCleantimeProfile()],
          ),
          _Stored.annaAndBo => aStoredCleantimeProfiles(
            entries: [
              aCleantimeProfile(),
              aCleantimeProfile(name: bo),
            ],
          ),
          _Stored.cleanForAYearDaysFirst => {
            'cleanTimeUnitSort': 'dmy',
            ...aStoredCleantimeProfiles(
              entries: [
                aCleantimeProfile(cleanDate: september10.plusYears(years: -1)),
              ],
            ),
          },
        },
      );

  List<String> get values => List.unmodifiable(
    _tester
        .widgetList<Text>(find.byKey(const Key('cleantime-value')))
        .map((text) => text.data ?? ''),
  );

  CallCount get taps => _taps.taps;

  Map<String, String> get stored => _harness.storage.snapshot;

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> tapCard() =>
      _tester.tap(find.byKey(const Key('home-cleantime-card-0')));

  Future<void> cancelEveryDialog() async {
    await tap(key: const Key('cleantime-add-profile'));
    await tap(key: _cancel);
    await tap(key: const Key('cleantime-rename-profile'));
    await tap(key: _cancel);
    await tap(key: const Key('cleantime-delete-profile'));
    await tap(key: _cancel);
    await tap(key: const Key('cleantime-profile-selector'));
    await _tester.tapAt(const Offset(5, 5));
    await _tester.pumpAndSettle();
    await tap(key: const Key('cleantime-date-field'));
    await tap(key: _cancel);
  }

  Future<void> _pump({
    required Language language,
    required _FrameHeight height,
    required Widget child,
  }) async {
    await pumpFeature(
      tester: _tester,
      harness: _harness,
      language: language,
      child: goldenFrame(
        child: SizedBox(
          height: height.pixels,
          child: ColoredBox(color: NaColors.light.background, child: child),
        ),
      ),
    );
    await _tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = element.widget as Image;
        await precacheImage(image.image, element);
      }
    });
    await _tester.pumpAndSettle();
  }
}
