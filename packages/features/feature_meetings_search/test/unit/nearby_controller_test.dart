@Tags(['unit'])
library;

import 'dart:async';

import 'package:feature_meetings_search/feature_meetings_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('radius', () {
    test('starts from the stored search range', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '20'},
        delivery: _atAarhus,
      );

      await fixture.open();

      expect(fixture.state.radius, const RadiusChosen(radius: Km(20)));
    });

    test('searches with the stored search range', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '20'},
        delivery: _atAarhus,
      );

      await fixture.open();

      expect(fixture.queries, [
        NearbyQuery(centre: _aarhus, radius: const Km(20)),
      ]);
    });

    test('a slider change shows the latest radius at once', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      await fixture.open();

      await fixture.slide(
        to: const Km(25),
        thenWait: const Duration(milliseconds: 300),
      );
      await fixture.slide(to: const Km(30), thenWait: Duration.zero);

      expect(fixture.state.radius, const RadiusChosen(radius: Km(30)));
    });

    test('a slider change waits 500 ms after the last change', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      await fixture.open();

      await fixture.slide(
        to: const Km(25),
        thenWait: const Duration(milliseconds: 300),
      );
      await fixture.slide(
        to: const Km(30),
        thenWait: const Duration(milliseconds: 499),
      );

      expect(fixture.queries, hasLength(1));
    });

    test('a slider change searches 500 ms after the last change', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      await fixture.open();

      await fixture.slide(
        to: const Km(25),
        thenWait: const Duration(milliseconds: 300),
      );
      await fixture.slide(
        to: const Km(30),
        thenWait: const Duration(milliseconds: 500),
      );

      expect(fixture.queries, [
        _aroundAarhus,
        NearbyQuery(centre: _aarhus, radius: const Km(30)),
      ]);
      expect(fixture.positionCalls, const CallCount(1));
    });

    test('a slider change never writes the setting', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '15'},
        delivery: _atAarhus,
      );
      await fixture.open();

      await fixture.slide(
        to: const Km(40),
        thenWait: NearbyMeetingsController.sliderDebounce,
      );

      expect(fixture.stored, {'searchRange': '15'});
      expect(fixture.writes, isEmpty);
    });

    test('a new page visit starts again from the stored radius', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '15'},
        delivery: _atAarhus,
      );
      await fixture.visitSlideAndLeave(radius: const Km(40));

      await fixture.open();

      expect(fixture.state.radius, const RadiusChosen(radius: Km(15)));
    });
  });

  group('locating', () {
    test('a fix searches around the device position', () async {
      final fixture = _Fixture(delivery: _atAarhus);

      await fixture.open();

      expect(fixture.queries, [_aroundAarhus]);
      expect(fixture.results, _mondayAtAarhus);
    });

    test('a fix brackets locating and finding meetings', () async {
      final fixture = _Fixture(delivery: _atAarhus);

      await fixture.open();

      expect(fixture.started, [
        BusyActivity.locating,
        BusyActivity.findingMeetings,
      ]);
      expect(fixture.ended, [
        BusyActivity.locating,
        BusyActivity.findingMeetings,
      ]);
    });

    test('with permission the search waits 10 s for a fix', () async {
      final fixture = _Fixture(delivery: const FixNever());
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 9));

      expect(fixture.queries, isEmpty);
      expect(fixture.ended, isEmpty);
    });

    test('without a fix in 10 s the fallback is searched', () async {
      final fixture = _Fixture(delivery: const FixNever());
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 9));
      await fixture.advance(by: const Duration(seconds: 1));

      expect(fixture.queries, [_aroundFallback]);
      expect(
        fixture.results,
        Shown(meetings: [_monday], origin: const DefaultPosition()),
      );
      expect(fixture.ended.first, BusyActivity.locating);
    });

    test('a fix after the timeout searches again', () async {
      final fixture = _Fixture(
        delivery: FixAfter(
          delay: const Duration(seconds: 22),
          fix: Located(point: _aarhus),
        ),
      );
      await fixture.open();
      await fixture.advance(by: const Duration(seconds: 10));
      fixture.answerNearby(meetings: [_friday]);

      await fixture.advance(by: const Duration(seconds: 12));

      expect(fixture.queries, [_aroundFallback, _aroundAarhus]);
      expect(fixture.results, _fridayAtAarhus);
    });

    test('without permission the platform is asked', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        answer: PromptAnswer.ignore,
        delivery: const FixNever(),
      );

      await fixture.open();

      expect(fixture.requestCalls, const CallCount(1));
    });

    test('without permission the prompt gets 45 s', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        answer: PromptAnswer.ignore,
        delivery: const FixNever(),
      );
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 44));

      expect(fixture.queries, isEmpty);
    });

    test('an unanswered prompt searches the fallback after 45 s', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        answer: PromptAnswer.ignore,
        delivery: const FixNever(),
      );
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 44));
      await fixture.advance(by: const Duration(seconds: 1));

      expect(fixture.queries, [_aroundFallback]);
    });

    test('a refused permission searches at once', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        answer: PromptAnswer.refuse,
        delivery: const FixNever(),
      );

      await fixture.open();

      expect(fixture.queries, [_aroundFallback]);
      expect(fixture.positionCalls, const CallCount(0));
      expect(fixture.pendingActions, 0);
    });

    test('an already refused permission still asks the platform', () async {
      final fixture = _Fixture(
        access: LocationAccess.refused,
        answer: PromptAnswer.refuse,
      );

      await fixture.open();

      expect(fixture.requestCalls, const CallCount(1));
      expect(fixture.queries, [_aroundFallback]);
    });

    test('a prompt answered with yes goes on to locate', () async {
      final fixture = _Fixture(
        access: LocationAccess.askable,
        delivery: _atAarhus,
      );

      await fixture.open();

      expect(fixture.queries, [_aroundAarhus]);
    });

    test('services being off searches at once on the best origin', () async {
      final fixture = _Fixture(delivery: const FixAtOnce(fix: ServicesOff()));

      await fixture.open();

      expect(fixture.queries, [_aroundFallback]);
      expect(fixture.pendingActions, 0);
    });

    test('a refused access searches at once on the best origin', () async {
      final fixture = _Fixture(delivery: const FixAtOnce(fix: AccessRefused()));

      await fixture.open();

      expect(fixture.queries, [_aroundFallback]);
      expect(fixture.pendingActions, 0);
    });

    test('no fix searches at once on the best origin', () async {
      final fixture = _Fixture(delivery: const FixAtOnce(fix: NoFix()));

      await fixture.open();

      expect(fixture.queries, [_aroundFallback]);
      expect(fixture.pendingActions, 0);
    });

    test('a missing fix after the timeout changes nothing', () async {
      final fixture = _Fixture(
        delivery: const FixAfter(delay: Duration(seconds: 15), fix: NoFix()),
      );
      await fixture.open();

      await fixture.advance(by: const Duration(seconds: 15));

      expect(fixture.queries, [_aroundFallback]);
    });
  });

  group('relocating', () {
    test('relocating keeps the last real position', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      await fixture.open();

      await fixture.relocate(delivery: const FixNever());
      await fixture.advance(by: const Duration(seconds: 10));

      expect(fixture.queries, [_aroundAarhus, _aroundAarhus]);
      expect(fixture.results, _mondayAtAarhus);
    });

    test('relocating restarts the wait for a fix', () async {
      final fixture = _Fixture(delivery: const FixNever());
      await fixture.open();
      await fixture.advance(by: const Duration(seconds: 5));

      await fixture.relocate(delivery: const FixNever());
      await fixture.advance(by: const Duration(seconds: 5));

      expect(fixture.queries, isEmpty);
    });

    test('relocating supersedes the locate still running', () async {
      final fixture = _Fixture(delivery: const FixNever());
      await fixture.open();
      await fixture.advance(by: const Duration(seconds: 5));

      await fixture.relocate(delivery: const FixNever());
      await fixture.advance(by: const Duration(seconds: 5));
      await fixture.advance(by: const Duration(seconds: 5));

      expect(fixture.queries, [_aroundFallback]);
      expect(fixture.started, [
        BusyActivity.locating,
        BusyActivity.locating,
        BusyActivity.findingMeetings,
      ]);
    });
  });

  group('results', () {
    test('a newer result is shown first', () async {
      final fixture = _Fixture(delivery: _atAarhus)
        ..serveNearby(radius: const Km(30), meetings: [_friday])
        ..holdNearby();
      await fixture.open();

      await fixture.slide(
        to: const Km(30),
        thenWait: NearbyMeetingsController.sliderDebounce,
      );

      expect(fixture.results, _fridayAtAarhus);
    });

    test('an older result is discarded', () async {
      final fixture = _Fixture(delivery: _atAarhus)
        ..serveNearby(radius: const Km(30), meetings: [_friday]);
      final narrow = fixture.holdNearby();
      await fixture.open();
      await fixture.slide(
        to: const Km(30),
        thenWait: NearbyMeetingsController.sliderDebounce,
      );

      narrow.open();
      await fixture.flush();

      expect(fixture.results, _fridayAtAarhus);
      expect(fixture.ended, hasLength(fixture.started.length));
    });

    test('previous results stay while searching again', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      await fixture.open();
      fixture.holdNearby();

      await fixture.slide(
        to: const Km(30),
        thenWait: NearbyMeetingsController.sliderDebounce,
      );

      expect(fixture.results, _mondayAtAarhus);
    });

    test('the wider search is queried once answered', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      await fixture.open();
      final wide = fixture.holdNearby();
      await fixture.slide(
        to: const Km(30),
        thenWait: NearbyMeetingsController.sliderDebounce,
      );

      wide.open();
      await fixture.flush();

      expect(
        fixture.queries.last,
        NearbyQuery(centre: _aarhus, radius: const Km(30)),
      );
    });
  });

  group('retrying', () {
    test('a failed search is shown', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '25'},
        delivery: _atAarhus,
        nearby: _Fetch.failsUntilRetried,
      );

      await fixture.open();

      expect(fixture.results, const SearchFailed());
    });

    test('a retry awaits the first result again', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '25'},
        delivery: _atAarhus,
        nearby: _Fetch.failsUntilRetried,
      );
      await fixture.open();

      final retried = fixture.retry();

      expect(fixture.results, const AwaitingFirstResult());
      await retried;
    });

    test('a failure can be retried with the same origin and radius', () async {
      final fixture = _Fixture(
        storedValues: {'searchRange': '25'},
        delivery: _atAarhus,
        nearby: _Fetch.failsUntilRetried,
      );
      await fixture.open();

      await fixture.retry();

      expect(fixture.queries, [
        NearbyQuery(centre: _aarhus, radius: const Km(25)),
        NearbyQuery(centre: _aarhus, radius: const Km(25)),
      ]);
      expect(fixture.results, _mondayAtAarhus);
    });
  });

  group('leaving the page', () {
    test('ends the locate span', () async {
      final fixture = _Fixture(
        delivery: FixAfter(
          delay: const Duration(seconds: 5),
          fix: Located(point: _aarhus),
        ),
      );

      await fixture.visitAndLeave();

      expect(fixture.ended, [BusyActivity.locating]);
    });

    test('ignores a late fix', () async {
      final fixture = _Fixture(
        delivery: FixAfter(
          delay: const Duration(seconds: 5),
          fix: Located(point: _aarhus),
        ),
      );
      await fixture.visitAndLeave();

      await fixture.advance(by: const Duration(seconds: 15));

      expect(fixture.queries, isEmpty);
      expect(fixture.pendingActions, 0);
    });

    test('ends a pending search span at once', () async {
      final fixture = _Fixture(delivery: _atAarhus)..holdNearby();

      await fixture.visitAndLeave();

      expect(fixture.ended, [
        BusyActivity.locating,
        BusyActivity.findingMeetings,
      ]);
    });

    test('a late search result ends no further span', () async {
      final fixture = _Fixture(delivery: _atAarhus);
      final gate = fixture.holdNearby();
      await fixture.visitAndLeave();

      gate.open();
      await fixture.flush();

      expect(fixture.ended, hasLength(2));
    });
  });

  group('state values', () {
    test('shown results compare by value', () {
      final shown = Shown(meetings: [_monday], origin: const DefaultPosition());

      final same = Shown(meetings: [_monday], origin: const DefaultPosition());

      expect(shown, same);
      expect(shown.hashCode, same.hashCode);
    });

    test('shown results differ by their meetings', () {
      final shown = Shown(meetings: [_monday], origin: const DefaultPosition());

      expect(shown, isNot(Shown(meetings: [_friday], origin: shown.origin)));
      expect(
        shown,
        isNot(Shown(meetings: [_monday, _friday], origin: shown.origin)),
      );
    });

    test('result states without data share a hash code', () {
      expect(const SearchFailed().hashCode, const SearchFailed().hashCode);
      expect(
        const AwaitingFirstResult().hashCode,
        const AwaitingFirstResult().hashCode,
      );
    });

    test('nearby states compare by value', () {
      const state = NearbyState(
        radius: RadiusChosen(radius: Km(15)),
        results: AwaitingFirstResult(),
      );

      const same = NearbyState(
        radius: RadiusChosen(radius: Km(15)),
        results: AwaitingFirstResult(),
      );

      expect(state, same);
      expect(state.hashCode, same.hashCode);
    });

    test('a nearby state takes a new radius', () {
      const state = NearbyState(
        radius: RadiusChosen(radius: Km(15)),
        results: AwaitingFirstResult(),
      );

      final changed = state.withRadius(radius: const Km(20));

      expect(changed.radius, const RadiusChosen(radius: Km(20)));
    });
  });
}

final GeoPoint _aarhus = aGeoPoint(
  latitude: const Latitude(56.15),
  longitude: const Longitude(10.2),
);

final FixDelivery _atAarhus = FixAtOnce(fix: Located(point: _aarhus));

final NearbyQuery _aroundAarhus = NearbyQuery(
  centre: _aarhus,
  radius: const Km(15),
);

const NearbyQuery _aroundFallback = NearbyQuery(
  centre: GeoPoint.searchFallback,
  radius: Km(15),
);

final Meeting _monday = aMeeting(id: 1, weekday: Weekday.monday);
final Meeting _friday = aMeeting(id: 2, weekday: Weekday.friday);

final Shown _mondayAtAarhus = Shown(
  meetings: [_monday],
  origin: DevicePosition(point: _aarhus),
);

final Shown _fridayAtAarhus = Shown(
  meetings: [_friday],
  origin: DevicePosition(point: _aarhus),
);

enum _Fetch { succeeds, failsUntilRetried }

final class _Fixture {
  factory _Fixture({
    Map<String, String> storedValues = const {},
    LocationAccess access = LocationAccess.granted,
    PromptAnswer answer = PromptAnswer.grant,
    FixDelivery delivery = const FixAtOnce(fix: NoFix()),
    _Fetch nearby = _Fetch.succeeds,
  }) {
    final harness = TestContainer.build(storedValues: storedValues);
    addTearDown(harness.dispose);
    harness.geolocation
      ..currentAccess = access
      ..promptAnswer = answer
      ..delivery = delivery;
    harness.meetingSearch.nearby = switch (nearby) {
      _Fetch.succeeds => Ok(value: [_monday]),
      _Fetch.failsUntilRetried => const Err(
        error: NetworkFailure(detail: 'offline'),
      ),
    };
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  NearbyMeetingsController get _controller =>
      _harness.read(nearbyMeetingsProvider.notifier);

  NearbyState get state => _harness.read(nearbyMeetingsProvider);

  NearbyResults get results => state.results;

  List<NearbyQuery> get queries =>
      List.unmodifiable(_harness.meetingSearch.nearbyQueries);

  List<BusyActivity> get started => List.unmodifiable(
    _harness.events.recordedOf<BusyStarted>().map((event) => event.activity),
  );

  List<BusyActivity> get ended => List.unmodifiable(
    _harness.events.recordedOf<BusyEnded>().map((event) => event.activity),
  );

  CallCount get positionCalls => _harness.geolocation.positionCalls;

  CallCount get requestCalls => _harness.geolocation.requestCalls;

  int get pendingActions => _harness.time.pendingActions;

  Map<String, String> get stored => _harness.storage.snapshot;

  List<StorageKey> get writes => _harness.storage.writes;

  PortGate holdNearby() => _harness.meetingSearch.holdNearby();

  void serveNearby({required Km radius, required List<Meeting> meetings}) =>
      _harness.meetingSearch.serveNearby(
        radius: radius,
        result: Ok(value: meetings),
      );

  void answerNearby({required List<Meeting> meetings}) =>
      _harness.meetingSearch.nearby = Ok(value: meetings);

  Future<void> open() async {
    final subscription = _harness.container.listen(
      nearbyMeetingsProvider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    await flush();
  }

  Future<void> visitAndLeave() async {
    final subscription = _harness.container.listen(
      nearbyMeetingsProvider,
      (previous, next) {},
    );
    await flush();
    subscription.close();
    await flush();
  }

  Future<void> visitSlideAndLeave({required Km radius}) async {
    final subscription = _harness.container.listen(
      nearbyMeetingsProvider,
      (previous, next) {},
    );
    await flush();
    _controller.changeRadius(radius: radius);
    subscription.close();
    await flush();
  }

  Future<void> slide({required Km to, required Duration thenWait}) async {
    _controller.changeRadius(radius: to);
    await advance(by: thenWait);
  }

  Future<void> relocate({required FixDelivery delivery}) async {
    _harness.geolocation.delivery = delivery;
    unawaited(_controller.locate());
    await flush();
  }

  Future<void> retry() {
    answerNearby(meetings: [_monday]);
    return _controller.retry();
  }

  Future<void> advance({required Duration by}) async {
    _harness.time.advance(by: by);
    await flush();
  }

  Future<void> flush() async {
    for (var turn = 0; turn < 10; turn += 1) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}
