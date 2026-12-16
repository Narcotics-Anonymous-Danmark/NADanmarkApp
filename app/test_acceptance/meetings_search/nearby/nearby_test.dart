@Tags(['acceptance'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../../support/meetings.dart';
import '../../support/nearby.dart';
import '../../support/pump_app.dart';

void main() {
  group('Requirement: BMLT endpoints', () {
    testWidgets('Empty object means no meetings', (tester) async {
      await _Fixture.open(
        tester: tester,
        server: _Server.empty,
        fix: _Fix.none,
      );

      expect(pageText('Nothing found'), findsOneWidget);
      expect(pageText('The meetings could not be loaded'), findsNothing);
    });

    testWidgets('Radius query carries the exact parameters', (tester) async {
      final fixture = await _Fixture.open(tester: tester, fix: _Fix.none);

      expect(fixture.requests, [
        Uri.parse(
          '$tomato?switcher=GetSearchResults&geo_width_km=15'
          '&long_val=8.4606976&lat_val=55.476224'
          '&sort_keys=longitude,latitude&callingApp=bmlt_search_3_ionic',
        ),
      ]);
    });
  });

  group('Requirement: Meetings nearby', () {
    testWidgets('Search uses the default radius setting', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {'searchRange': '20'},
      );

      expect(fixture.requests, [nearbyUri(at: aarhus, radius: const Km(20))]);
      expect(fixture.slider, const Km(20));
    });

    testWidgets('Slider re-searches without relocating', (tester) async {
      final fixture = await _Fixture.open(tester: tester);
      final positionsBefore = fixture.positionCalls;

      await fixture.slideTo(radius: const Km(30));
      await fixture.wait(by: _debounce - const Duration(milliseconds: 1));
      expect(fixture.requests, hasLength(1));
      await fixture.wait(by: const Duration(milliseconds: 1));

      expect(fixture.requests, [
        nearbyUri(at: aarhus, radius: const Km(15)),
        nearbyUri(at: aarhus, radius: const Km(30)),
      ]);
      expect(fixture.positionCalls, positionsBefore);
    });

    testWidgets('Fallback to default coordinates', (tester) async {
      final fixture = await _Fixture.open(tester: tester, fix: _Fix.none);

      expect(fixture.requests, [_fallbackRequest]);
    });

    testWidgets('Slider shows the current radius', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {'searchRange': '20'},
      );
      expect(pageText('Search radius: 20 km'), findsOneWidget);

      await fixture.slideTo(radius: const Km(35));

      expect(fixture.slider, const Km(35));
      expect(pageText('Search radius: 35 km'), findsOneWidget);
    });

    testWidgets('Slider does not change the setting', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {'searchRange': '15'},
      );

      await fixture.slideTo(radius: const Km(40));
      await fixture.wait(by: _debounce);
      expect(fixture.stored['searchRange'], '15');
      await fixture.leaveAndReturn();

      expect(fixture.slider, const Km(15));
    });

    testWidgets('Older result is discarded', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        server: _Server.byRadius,
        hold: _Hold.narrow,
        settleWith: AppSettle.frames,
      );

      await fixture.slideTo(radius: const Km(30));
      await fixture.wait(by: _debounce);
      expect(fixture.label(day: Weekday.friday), 'Friday (2)');
      await fixture.releaseHeld();

      expect(fixture.label(day: Weekday.friday), 'Friday (2)');
      expect(_Fixture.section(day: Weekday.monday), findsNothing);
    });

    testWidgets('Previous results stay while searching again', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        server: _Server.byRadius,
      );
      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
      final wide = fixture.hold(radius: const Km(30));

      await fixture.slideTo(radius: const Km(30));
      await fixture.wait(by: _debounce);
      expect(fixture.requests, hasLength(2));
      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
      wide.release();
      await settle(tester);

      expect(_Fixture.section(day: Weekday.monday), findsNothing);
      expect(fixture.label(day: Weekday.friday), 'Friday (2)');
    });
  });

  group('Requirement: Location acquisition and timeouts', () {
    testWidgets('Permission granted times out after 10 seconds', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        fix: _Fix.never,
        settleWith: AppSettle.frames,
      );
      expect(fixture.status, 'Locating…');

      await fixture.wait(by: const Duration(seconds: 9));
      expect(fixture.requests, isEmpty);
      await fixture.waitAndSettle(by: const Duration(seconds: 1));

      expect(fixture.requests, [_fallbackRequest]);
      expect(loadingBar(), findsNothing);
    });

    testWidgets('Late position triggers a second search', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        fix: _Fix.aarhusAfter22Seconds,
        settleWith: AppSettle.frames,
      );

      await fixture.waitAndSettle(by: const Duration(seconds: 10));
      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
      fixture.serve(reply: fridayMeetings());
      await fixture.waitAndSettle(by: const Duration(seconds: 12));

      expect(fixture.requests, [
        _fallbackRequest,
        nearbyUri(at: aarhus, radius: const Km(15)),
      ]);
      expect(_Fixture.section(day: Weekday.monday), findsNothing);
      expect(fixture.label(day: Weekday.friday), 'Friday (2)');
    });

    testWidgets('Without permission the timeout is 45 seconds', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        access: LocationAccess.askable,
        answer: PromptAnswer.ignore,
        fix: _Fix.never,
        settleWith: AppSettle.frames,
      );
      expect(fixture.requestCalls, const CallCount(1));

      await fixture.wait(by: const Duration(seconds: 44));
      expect(fixture.requests, isEmpty);
      await fixture.waitAndSettle(by: const Duration(seconds: 1));

      expect(fixture.requests, [_fallbackRequest]);
    });

    testWidgets('Refused permission searches at once', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        access: LocationAccess.askable,
        answer: PromptAnswer.refuse,
        fix: _Fix.never,
      );

      expect(fixture.requests, [_fallbackRequest]);
      expect(loadingBar(), findsNothing);
      expect(fixture.positionCalls, const CallCount(0));
    });

    testWidgets('Location services off searches at once', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        fix: _Fix.servicesOff,
      );

      expect(fixture.requests, [_fallbackRequest]);
      expect(loadingBar(), findsNothing);
    });

    testWidgets('Relocating keeps the last real position', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      await fixture.relocateWithoutFix();

      expect(fixture.requests, [
        nearbyUri(at: aarhus, radius: const Km(15)),
        nearbyUri(at: aarhus, radius: const Km(15)),
      ]);
      expect(find.byKey(locationNotSetNote), findsNothing);
    });
  });

  group('Requirement: Nearby results states', () {
    testWidgets('No meetings in range', (tester) async {
      await _Fixture.open(tester: tester, server: _Server.empty);

      expect(pageText('Nothing found'), findsOneWidget);
      expect(loadingBar(), findsNothing);
    });

    testWidgets('Failed nearby search can be retried', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        server: _Server.unreachable,
        stored: const {'searchRange': '25'},
      );
      expect(pageText('The meetings could not be loaded'), findsOneWidget);
      expect(loadingBar(), findsNothing);
      fixture.serve(reply: mondayMeeting());

      await fixture.retry();

      expect(fixture.requests, [
        nearbyUri(at: aarhus, radius: const Km(25)),
        nearbyUri(at: aarhus, radius: const Km(25)),
      ]);
      expect(pageText('The meetings could not be loaded'), findsNothing);
      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
    });

    testWidgets('Default coordinates are disclosed', (tester) async {
      await _Fixture.open(tester: tester, fix: _Fix.none);

      expect(find.byKey(locationNotSetNote), findsOneWidget);
      expect(
        find.ancestor(
          of: pageText('Location not set'),
          matching: find.byType(NaErrorState),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Real position shows no location error', (tester) async {
      await _Fixture.open(tester: tester);

      expect(find.byKey(locationNotSetNote), findsNothing);
      expect(pageText('Location not set'), findsNothing);
    });
  });

  group('Requirement: Location permission', () {
    testWidgets('Permission is not requested elsewhere', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        server: _Server.empty,
        fix: _Fix.none,
        location: MenuDestination.home.path,
      );

      await fixture.visitFromMenu(entry: const Key('menu-meetings'));
      await fixture.visitFromMenu(entry: const Key('menu-settings'));
      await fixture.visitFromMenu(entry: const Key('menu-home'));

      expect(fixture.geolocationCalls, const CallCount(0));
    });

    testWidgets('Position is not persisted', (tester) async {
      final fixture = await _Fixture.open(tester: tester);

      expect(fixture.positionCalls, const CallCount(1));
      expect(
        fixture.stored.values.where(
          (value) => value.contains('56.15') || value.contains('10.2'),
        ),
        isEmpty,
      );
    });
  });

  group('Requirement: Loading states', () {
    testWidgets('Loader text while searching', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        hold: _Hold.narrow,
        settleWith: AppSettle.frames,
      );
      expect(fixture.status, 'Finding meetings…');

      await fixture.releaseHeld();

      expect(loadingBar(), findsNothing);
    });
  });
}

const Duration _debounce = Duration(milliseconds: 500);

final Uri _fallbackRequest = nearbyUri(
  at: GeoPoint.searchFallback,
  radius: const Km(15),
);

enum _Server { monday, empty, unreachable, byRadius }

enum _Fix { aarhus, aarhusAfter22Seconds, none, never, servicesOff }

enum _Hold { none, narrow }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required AppHarness app,
    required BmltServerMimic bmlt,
    required List<BmltHeld> held,
  }) : _tester = tester,
       _app = app,
       _bmlt = bmlt,
       _held = held;

  final WidgetTester _tester;
  final AppHarness _app;
  final BmltServerMimic _bmlt;
  final List<BmltHeld> _held;

  static Future<_Fixture> open({
    required WidgetTester tester,
    _Server server = _Server.monday,
    _Fix fix = _Fix.aarhus,
    _Hold hold = _Hold.none,
    Map<String, String> stored = const {},
    LocationAccess access = LocationAccess.granted,
    PromptAnswer answer = PromptAnswer.grant,
    RoutePath location = nearbyPath,
    AppSettle settleWith = AppSettle.idle,
  }) async {
    final bmlt = switch (server) {
      _Server.monday => nearbyServing(reply: mondayMeeting()),
      _Server.empty => nearbyServing(),
      _Server.unreachable => nearbyServing(reply: const BmltUnreachable()),
      _Server.byRadius =>
        nearbyServing()
          ..serveNearby(radius: const Km(15), reply: mondayMeeting())
          ..serveNearby(radius: const Km(30), reply: fridayMeetings()),
    };
    final held = switch (hold) {
      _Hold.none => <BmltHeld>[],
      _Hold.narrow => [bmlt.holdNearby(radius: const Km(15))],
    };
    final app = await pumpNearby(
      tester: tester,
      bmlt: bmlt,
      storedValues: {...inEnglish, ...stored},
      access: access,
      answer: answer,
      delivery: switch (fix) {
        _Fix.aarhus => locatedAt(aarhus),
        _Fix.aarhusAfter22Seconds => FixAfter(
          delay: const Duration(seconds: 22),
          fix: Located(point: aarhus),
        ),
        _Fix.none => const FixAtOnce(fix: NoFix()),
        _Fix.never => const FixNever(),
        _Fix.servicesOff => const FixAtOnce(fix: ServicesOff()),
      },
      location: location,
      settleWith: settleWith,
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app, bmlt: bmlt, held: held);
  }

  static Finder section({required Weekday day}) => sectionHeader(day.name);

  List<Uri> get requests => nearbyRequests(_bmlt);

  Km get slider => sliderValue(_tester);

  String get status => loadingText(_tester);

  Map<String, String> get stored => _app.storage.snapshot;

  CallCount get positionCalls => _app.geolocation.positionCalls;

  CallCount get requestCalls => _app.geolocation.requestCalls;

  CallCount get geolocationCalls => _app.geolocation.calls;

  String label({required Weekday day}) => sectionLabel(_tester, day.name);

  BmltHeld hold({required Km radius}) => _bmlt.holdNearby(radius: radius);

  void serve({required BmltReply reply}) =>
      _bmlt.serve(endpoint: BmltEndpoint.nearby, reply: reply);

  Future<void> releaseHeld() async {
    for (final gate in _held) {
      gate.release();
    }
    await settle(_tester);
  }

  Future<void> slideTo({required Km radius}) =>
      moveNearbySlider(tester: _tester, to: radius);

  Future<void> wait({required Duration by}) =>
      advance(tester: _tester, app: _app, by: by);

  Future<void> waitAndSettle({required Duration by}) async {
    await wait(by: by);
    await settle(_tester);
  }

  Future<void> retry() async {
    await _tester.tap(find.byKey(const Key('meetings-retry')));
    await settle(_tester);
  }

  Future<void> relocateWithoutFix() async {
    _app.geolocation.delivery = const FixNever();
    await _tester.tap(find.byKey(locateButton));
    await pumpFrames(_tester);
    await waitAndSettle(by: const Duration(seconds: 10));
  }

  Future<void> visitFromMenu({required Key entry}) async {
    await openMenu(_tester);
    await _tester.tap(find.byKey(entry));
    await settle(_tester);
  }

  Future<void> leaveAndReturn() async {
    await openMenu(_tester);
    await _tester.tap(find.byKey(const Key('menu-home')));
    await _tester.pumpAndSettle();
    await visitFromMenu(entry: const Key('menu-nearby'));
  }
}
