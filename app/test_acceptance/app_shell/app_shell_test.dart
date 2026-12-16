@Tags(['acceptance'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/meetings.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: Side menu entries', () {
    testWidgets('Menu lists the twelve entries in legacy order', (
      tester,
    ) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openSideMenu();

      expect(fixture.menuLabels, [
        'Hjem',
        'Kort',
        'Møder i nærheden',
        'Mødeliste',
        'Dagens tekst',
        'Cleantimeberegner',
        'Arrangementer',
        'Lydbøger',
        'Speaks',
        'Gruppeoplæsninger',
        'Indstillinger',
        'Om denne app / Kontakt',
      ]);
      expect(fixture.menuTops, List.of(fixture.menuTops)..sort());
    });

    testWidgets('Menu entry navigates and closes the menu', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      await fixture.openSideMenu();

      await fixture.tap(key: const Key('menu-events'));

      expect(pageText('Arrangementer'), findsOneWidget);
      expect(fixture.menu, NaDrawerVisibility.closed);

      await fixture.goBack();

      expect(find.byKey(_welcome), findsOneWidget);
    });
  });

  group('Requirement: Version display in the menu', () {
    testWidgets('Version row shows the build version', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        appInfo: anAppInfo(version: '2.0.0'),
      );

      await fixture.openSideMenu();

      expect(find.text('Version: 2.0.0'), findsOneWidget);
    });
  });

  group('Requirement: Routes', () {
    testWidgets('Root redirects to home', (tester) async {
      await _Fixture.open(tester: tester, location: const RoutePath('/'));

      expect(find.byKey(_welcome), findsOneWidget);
    });

    testWidgets('Unknown route falls back to home', (tester) async {
      await _Fixture.open(
        tester: tester,
        location: const RoutePath('/nowhere'),
      );

      expect(find.byKey(_welcome), findsOneWidget);
    });

    testWidgets('Municipality sub-page keeps the menu entry', (tester) async {
      final fixture = await _Fixture.openMeetings(
        tester: tester,
        municipality: const MunicipalityName('København'),
      );
      expect(pageText('København'), findsWidgets);

      await fixture.openSideMenu();

      expect(
        fixture.menuSelection(key: const Key('menu-meetings')),
        NaSelection.selected,
      );
    });
  });

  group('Requirement: Page header with menu button', () {
    testWidgets('Header shows title and menu button', (tester) async {
      await _Fixture.open(tester: tester, location: _settings);

      expect(find.byKey(const Key('menu-button')), findsOneWidget);
      expect(pageText('Indstillinger'), findsOneWidget);
    });
  });

  group('Requirement: Hardware back button', () {
    testWidgets('Back from a page returns home', (tester) async {
      final fixture = await _Fixture.open(tester: tester, location: _settings);

      await fixture.goBack();

      expect(find.byKey(_welcome), findsOneWidget);
      expect(fixture.systemPops, isEmpty);
    });

    testWidgets('Back from a book page returns to the audiobooks list', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/basic-text'),
      );
      expect(pageText('Basis Tekst'), findsOneWidget);

      await fixture.goBack();

      expect(pageText('Lydbøger'), findsOneWidget);
    });

    testWidgets('Back on home leaves the app', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.goBack();

      expect(fixture.systemPops, ['SystemNavigator.pop']);
    });

    testWidgets('Back from municipality meetings returns to the list', (
      tester,
    ) async {
      final fixture = await _Fixture.openMeetings(
        tester: tester,
        municipality: _aarhus,
        listed: const [_aarhus],
      );

      await fixture.goBack();

      expect(pageText('Meetings'), findsOneWidget);
      expect(find.byKey(const Key('municipality-row-Aarhus')), findsOneWidget);
      expect(fixture.systemPops, isEmpty);
    });

    testWidgets('Back closes the formats popover first', (tester) async {
      final fixture = await _Fixture.openMeetings(
        tester: tester,
        municipality: _aarhus,
      );
      await fixture.openFormatsOnMonday();
      expect(find.byKey(const Key('formats-popover')), findsOneWidget);

      await fixture.goBack();

      expect(find.byKey(const Key('formats-popover')), findsNothing);
      expect(card(1), findsOneWidget);
      expect(pageText('Aarhus'), findsWidgets);
    });
  });

  group('Requirement: Global loading bar', () {
    testWidgets('Bar stays while any operation is pending', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.presentLocatingAndFinding();

      expect(find.byKey(_loadingBar), findsOneWidget);

      await fixture.dismissLoading();

      expect(find.byKey(_loadingBar), findsOneWidget);

      await fixture.dismissLoading();

      expect(find.byKey(_loadingBar), findsNothing);
    });

    testWidgets('Dismiss never goes negative', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.dismissLoading();

      expect(fixture.loading, const LoadingIdle());
      expect(find.byKey(_loadingBar), findsNothing);
    });
  });

  group('Requirement: Docked media player host', () {
    testWidgets('Player hidden when idle', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(find.byType(DockedPlayerHost), findsOneWidget);
      expect(fixture.dockedPlayerHeight, 0);
      expect(fixture.pageBottomInset, 0);
    });
  });

  group('Requirement: Language applied at start', () {
    testWidgets('First start is Danish', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(find.text('Narcotics Anonymous Danmark'), findsOneWidget);
      expect(fixture.stored['language'], 'da');
    });

    testWidgets('Stored English is applied', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        storedValues: {'language': 'en'},
      );
      expect(find.text('Narcotics Anonymous Denmark'), findsOneWidget);

      await fixture.openSideMenu();

      expect(inMenu(find.text('Settings')), findsOneWidget);
    });
  });

  group('Requirement: Visual theme', () {
    testWidgets('Cards use the legacy palette', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/contact'),
      );

      final decoration = fixture.aboutCardDecoration;

      expect(decoration.color, const Color(0xFFEEEEEE));
      expect(decoration.border?.top.color, const Color(0xFF0A61AD));
      expect(decoration.border?.top.width, 1);
    });
  });
}

const Key _welcome = Key('welcome-title');
const Key _loadingBar = Key('global-loading-bar');
const RoutePath _settings = RoutePath('/settings');
const MunicipalityName _aarhus = MunicipalityName('Aarhus');

final class _Fixture {
  const _Fixture._({required WidgetTester tester, required AppHarness app})
    : _tester = tester,
      _app = app;

  final WidgetTester _tester;
  final AppHarness _app;

  static Future<_Fixture> open({
    required WidgetTester tester,
    RoutePath location = const RoutePath('/home'),
    Map<String, String> storedValues = const {},
    AppInfo appInfo = testAppInfo,
  }) async {
    final app = await pumpApp(
      tester: tester,
      initialLocation: location.value,
      container: realJftContainer(
        storedValues: storedValues,
        appInfo: appInfo,
      ),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  static Future<_Fixture> openMeetings({
    required WidgetTester tester,
    required MunicipalityName municipality,
    List<MunicipalityName> listed = const [],
  }) async {
    final app = await pumpMeetings(
      tester: tester,
      location: municipalityPath(municipality.value),
      bmlt: bmltServing(
        municipalities: List.unmodifiable(listed.map((name) => name.value)),
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 2, municipality: municipality.value),
        ],
      ),
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app);
  }

  List<String> get menuLabels => List.unmodifiable(
    MenuDestination.values.map(
      (destination) => _tester
          .widget<NaMenuTile>(find.byKey(Key('menu-${destination.name}')))
          .label,
    ),
  );

  List<double> get menuTops => List.unmodifiable(
    MenuDestination.values.map(
      (destination) =>
          _tester.getTopLeft(find.byKey(Key('menu-${destination.name}'))).dy,
    ),
  );

  NaSelection menuSelection({required Key key}) =>
      _tester.widget<NaMenuTile>(find.byKey(key)).selected;

  NaDrawerVisibility get menu => _app.container.read(menuControllerProvider);

  LoadingActivity get loading => _app.container.read(globalLoadingProvider);

  List<String> get systemPops => _app.systemPops;

  Map<String, String> get stored => _app.storage.snapshot;

  double get dockedPlayerHeight =>
      _tester.getSize(find.byType(DockedPlayerHost)).height;

  double get pageBottomInset =>
      _tester.widget<NaPageFrame>(find.byType(NaPageFrame)).bottomInset;

  BoxDecoration get aboutCardDecoration => switch (_tester
      .widget<DecoratedBox>(
        find
            .descendant(
              of: find.byKey(const Key('contact-about-app')),
              matching: find.byType(DecoratedBox),
            )
            .first,
      )
      .decoration) {
    final BoxDecoration decoration => decoration,
    Decoration() => throw StateError('the card is not a box'),
  };

  Future<void> openSideMenu() => openMenu(_tester);

  Future<void> goBack() => pressBack(_tester);

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> openFormatsOnMonday() async {
    await toggleDay(_tester, Weekday.monday.name);
    await openFormats(_tester, 1);
  }

  Future<void> presentLocatingAndFinding() async {
    _app.container.read(globalLoadingProvider.notifier)
      ..present(text: 'Locating…')
      ..present(text: 'Finding meetings…');
    await _tester.pump();
  }

  Future<void> dismissLoading() async {
    _app.container.read(globalLoadingProvider.notifier).dismiss();
    await _tester.pump();
  }
}
