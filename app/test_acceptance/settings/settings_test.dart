@Tags(['acceptance'])
library;

import 'package:feature_settings/feature_settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_testing/na_testing.dart';

import '../support/pump_app.dart';

void main() {
  group('Requirement: Language setting', () {
    testWidgets('Default language is Danish', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.valueOf(row: _Row.language), 'Dansk');
    });

    testWidgets('Switching to English re-renders immediately', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.choose(
        row: _Row.language,
        option: const NaLabel('Engelsk'),
      );

      expect(pageText('Settings'), findsOneWidget);
      expect(fixture.valueOf(row: _Row.language), 'English');
      expect(fixture.stored['language'], 'en');
    });
  });

  group('Requirement: First day of week setting', () {
    testWidgets('Default is Monday', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.valueOf(row: _Row.firstDay), 'Mandag');
    });

    testWidgets('Sunday first is persisted', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.choose(row: _Row.firstDay, option: const NaLabel('Søndag'));

      expect(fixture.stored['firstday'], 'su');
    });
  });

  group('Requirement: Cleantime unit order setting', () {
    testWidgets('Default unit order', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.valueOf(row: _Row.unitOrder), 'år - måneder - dage');
    });

    testWidgets('Days first is persisted', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.choose(
        row: _Row.unitOrder,
        option: const NaLabel('dage - måneder - år'),
      );

      expect(fixture.stored['cleanTimeUnitSort'], 'dmy');
    });
  });

  group('Requirement: Default search radius setting', () {
    testWidgets('Default radius is 15 km', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.radius, 15);
      expect(find.text('Standard søgeradius = 15 km'), findsOneWidget);
      expect(find.text('5 km'), findsOneWidget);
      expect(find.text('50 km'), findsOneWidget);
    });

    testWidgets('Radius is persisted on release', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.slideTo(fraction: const NaFraction(25 / 45));

      expect(fixture.stored['searchRange'], '30');
      expect(find.text('Standard søgeradius = 30 km'), findsOneWidget);
    });

    testWidgets('Radius bounds', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.slideTo(fraction: const NaFraction(-0.2));
      expect(fixture.stored['searchRange'], '5');

      await fixture.slideTo(fraction: const NaFraction(1.2));
      expect(fixture.stored['searchRange'], '50');
    });
  });

  group('Requirement: Selector dialogs', () {
    testWidgets('Cancel keeps the value', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      final writesBefore = fixture.writeCount;

      await fixture.openThenCancel(row: _Row.language);

      expect(fixture.valueOf(row: _Row.language), 'Dansk');
      expect(fixture.writeCount, writesBefore);
    });
  });

  group('Requirement: Typed settings store', () {
    testWidgets('Malformed stored value falls back', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: {'searchRange': 'abc'},
      );

      expect(fixture.radius, 15);
      expect(fixture.stored['searchRange'], '15');
    });

    testWidgets('A failed write keeps the settings in use', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: {'language': 'en'},
      );
      fixture.failWrites();

      await fixture.choose(row: _Row.language, option: const NaLabel('Danish'));

      expect(pageText('Settings'), findsOneWidget);
      expect(fixture.valueOf(row: _Row.language), 'English');
      expect(fixture.settings, isA<SettingsUnsaved>());
    });

    testWidgets('Settings are loaded before use', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.settings, isA<SettingsReady>());
    });
  });
}

enum _Row {
  language(key: Key('settings-language')),
  firstDay(key: Key('settings-first-day')),
  unitOrder(key: Key('settings-unit-order'))
  ;

  const _Row({required this.key});

  final Key key;
}

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  static const Key _slider = Key('settings-search-range-slider');

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    Map<String, String> storedValues = const {},
  }) async {
    final app = await pumpApp(
      tester: tester,
      initialLocation: '/settings',
      container: realJftContainer(storedValues: storedValues),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  String valueOf({required _Row row}) =>
      _tester.widget<NaListRow>(find.byKey(row.key)).value;

  int get radius => _tester.widget<NaSlider>(find.byKey(_slider)).value;

  Map<String, String> get stored => _app.storage.snapshot;

  int get writeCount => _app.storage.writes.length;

  SettingsState get settings => _app.container.read(settingsControllerProvider);

  void failWrites() => _app.storage.behaviour = WriteBehaviour.fail;

  Future<void> choose({required _Row row, required NaLabel option}) =>
      chooseOption(tester: _tester, row: row.key, option: option.value);

  Future<void> openThenCancel({required _Row row}) async {
    await _tester.tap(find.byKey(row.key));
    await _tester.pumpAndSettle();
    await _tester.tap(find.text('Annuller'));
    await _tester.pumpAndSettle();
  }

  Future<void> slideTo({required NaFraction fraction}) async {
    final rect = _tester.getRect(find.byKey(_slider));
    final x = (rect.left + 12 + fraction.value * (rect.width - 24)).clamp(
      rect.left + 1,
      rect.right - 1,
    );
    await _tester.tapAt(Offset(x, rect.center.dy));
    await _tester.pumpAndSettle();
  }
}
