@Tags(['widget'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('the shell frame', () {
    testWidgets('shows the page title', (tester) async {
      await _Fixture.open(tester: tester);

      expect(find.text('Indstillinger'), findsAtLeastNWidgets(1));
    });

    testWidgets('hides the loading bar while idle', (tester) async {
      await _Fixture.open(tester: tester);

      expect(_loadingBar, findsNothing);
    });

    testWidgets('shows the loading bar while loading', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.present(text: const NaLabel('Locating…'));

      expect(_loadingBar, findsOneWidget);
    });
  });

  group('the menu', () {
    testWidgets('opens from the menu button', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openMenu();

      expect(fixture.menu, NaDrawerVisibility.open);
    });

    testWidgets('shows the app version', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openMenu();

      expect(find.byKey(const Key('menu-version')), findsOneWidget);
      expect(find.text('Version: 2.0.0'), findsOneWidget);
    });

    testWidgets('selects the current destination', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.openMenu();

      expect(
        fixture.selectionOf(entry: const Key('menu-settings')),
        NaSelection.selected,
      );
    });
  });

  group('a book page with a docked player', () {
    testWidgets('renders the back affordance', (tester) async {
      await _Fixture.open(tester: tester, screen: _Screen.bookWithPlayer);

      expect(find.byKey(const Key('back-button')), findsOneWidget);
    });

    testWidgets('renders the docked player', (tester) async {
      await _Fixture.open(tester: tester, screen: _Screen.bookWithPlayer);

      expect(find.byKey(const Key('player')), findsOneWidget);
    });

    testWidgets('renders the home body', (tester) async {
      await _Fixture.open(tester: tester, screen: _Screen.bookWithPlayer);

      expect(find.byKey(const Key('welcome-title')), findsOneWidget);
      expect(find.byKey(const Key('card')), findsOneWidget);
    });

    testWidgets('leaves no bottom inset in the page frame', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.bookWithPlayer,
      );

      expect(fixture.frame.bottomInset, 0);
    });
  });

  group('footer', () {
    testWidgets('footer content is drawn in the page frame', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearbyWithFooter,
      );

      expect(
        fixture.frame.footer,
        isA<SizedBox>().having((box) => box.key, 'key', const Key('footer')),
      );
    });
  });

  group('busy activities', () {
    testWidgets('the locating activity shows the localised text', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearby,
      );

      await fixture.begin(activity: BusyActivity.locating);

      expect(fixture.loadingText, 'Finder position …');
    });

    testWidgets('the locating activity hides the bar when done', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearby,
      );
      final span = await fixture.begin(activity: BusyActivity.locating);

      await fixture.end(span: span);

      expect(_loadingBar, findsNothing);
    });

    testWidgets('the meeting-finding activity shows the localised text', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearby,
      );

      await fixture.begin(activity: BusyActivity.findingMeetings);

      expect(fixture.loadingText, 'Finder møder …');
    });

    testWidgets('the meeting-finding activity hides the bar when done', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearby,
      );
      final span = await fixture.begin(activity: BusyActivity.findingMeetings);

      await fixture.end(span: span);

      expect(_loadingBar, findsNothing);
    });

    testWidgets('the event-loading activity shows the localised text', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearby,
      );

      await fixture.begin(activity: BusyActivity.loadingEvents);

      expect(fixture.loadingText, 'Henter arrangementer …');
    });

    testWidgets('the event-loading activity hides the bar when done', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        screen: _Screen.nearby,
      );
      final span = await fixture.begin(activity: BusyActivity.loadingEvents);

      await fixture.end(span: span);

      expect(_loadingBar, findsNothing);
    });
  });
}

final Finder _loadingBar = find.byKey(const Key('global-loading-bar'));

enum _Screen { settings, bookWithPlayer, nearbyWithFooter, nearby }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  final WidgetTester _tester;
  final TestContainer _harness;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Screen screen = _Screen.settings,
  }) async {
    final harness = TestContainer.build(
      extra: switch (screen) {
        _Screen.bookWithPlayer => [
          dockedPlayerProvider.overrideWithValue(
            const PlayerDocked(
              player: SizedBox(key: Key('player'), height: 64),
              height: 64,
            ),
          ),
        ],
        _Screen.settings || _Screen.nearbyWithFooter || _Screen.nearby => [],
      },
    );
    addTearDown(harness.dispose);
    switch (screen) {
      case _Screen.settings:
        tester.view.physicalSize = const Size(600, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      case _Screen.bookWithPlayer || _Screen.nearbyWithFooter || _Screen.nearby:
        break;
    }
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: switch (screen) {
        _Screen.settings => NaShell(
          location: MenuDestination.settings.path,
          child: const ShellPage(
            title: 'Indstillinger',
            back: NoBack(),
            footer: NoFooter(),
            body: SizedBox.shrink(),
          ),
        ),
        _Screen.bookWithPlayer => NaShell(
          location: BookRoute.basicText.path,
          child: ShellPage(
            title: 'Basis Tekst',
            back: BackTo(parent: MenuDestination.audiobooks.path),
            footer: const NoFooter(),
            body: const HomeBody(cards: [SizedBox(key: Key('card'))]),
          ),
        ),
        _Screen.nearbyWithFooter => NaShell(
          location: MenuDestination.nearby.path,
          child: const ShellPage(
            title: 'Møder i nærheden',
            back: NoBack(),
            footer: FooterContent(
              child: SizedBox(key: Key('footer'), height: 40),
            ),
            body: SizedBox.shrink(),
          ),
        ),
        _Screen.nearby => NaShell(
          location: MenuDestination.nearby.path,
          child: const ShellPage(
            title: 'Møder i nærheden',
            back: NoBack(),
            footer: NoFooter(),
            body: SizedBox.shrink(),
          ),
        ),
      },
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  NaDrawerVisibility get menu => _harness.read(menuControllerProvider);

  NaPageFrame get frame =>
      _tester.widget<NaPageFrame>(find.byType(NaPageFrame));

  String get loadingText =>
      _tester.widget<NaIndeterminateBar>(_loadingBar).statusText;

  NaSelection selectionOf({required Key entry}) =>
      _tester.widget<NaMenuTile>(find.byKey(entry)).selected;

  Future<void> openMenu() async {
    await _tester.tap(find.byKey(const Key('menu-button')));
    await _tester.pumpAndSettle();
  }

  Future<void> present({required NaLabel text}) async {
    _harness.read(globalLoadingProvider.notifier).present(text: text.value);
    await _tester.pump();
  }

  Future<BusySpan> begin({required BusyActivity activity}) async {
    final span = BusyTracker(bus: _harness.events).begin(activity: activity);
    await _tester.pump();
    await _tester.pump();
    return span;
  }

  Future<void> end({required BusySpan span}) async {
    span.end();
    await _tester.pump();
    await _tester.pump();
  }
}
