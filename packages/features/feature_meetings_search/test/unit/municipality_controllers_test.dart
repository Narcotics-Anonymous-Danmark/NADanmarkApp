@Tags(['unit'])
library;

import 'package:feature_meetings_search/feature_meetings_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/misc.dart';

void main() {
  group('MunicipalitiesController', () {
    test('lists unique municipalities with Online last', () async {
      final fixture = _Fixture();

      final municipalities = await fixture.loadedMunicipalities();

      expect(municipalities.map((municipality) => '$municipality'), [
        'Aarhus',
        'København',
        'Online',
      ]);
    });

    test('an empty answer is an empty list', () async {
      final fixture = _Fixture(municipalities: _Municipalities.none);

      expect(await fixture.loadedMunicipalities(), isEmpty);
    });

    test('a failure is shown as failed', () async {
      final fixture = _Fixture(
        municipalities: _Municipalities.failingUntilRetried,
      );

      final state = await fixture.loadMunicipalities();

      expect(state, isA<Failed<List<Municipality>>>());
    });

    test('a failure can be retried', () async {
      final fixture = _Fixture(
        municipalities: _Municipalities.failingUntilRetried,
      );
      await fixture.loadMunicipalities();

      await fixture.retryMunicipalities();

      expect(fixture.municipalities, isA<Loaded<List<Municipality>>>());
    });

    test('loading and retrying bracket the busy activity', () async {
      final fixture = _Fixture(
        municipalities: _Municipalities.failingUntilRetried,
      );
      await fixture.loadMunicipalities();

      await fixture.retryMunicipalities();

      expect(fixture.busyStarted, hasLength(2));
      expect(fixture.busyEnded, hasLength(2));
    });
  });

  group('MunicipalityMeetingsController', () {
    test('keeps only the meetings of the municipality', () async {
      final fixture = _Fixture(
        meetings: [
          aMeeting(id: 1, municipality: 'Aarhus'),
          aMeeting(id: 2, municipality: 'København'),
        ],
      );

      final meetings = await fixture.loadedMeetings(municipality: _aarhus);

      expect(meetings.map((meeting) => meeting.id), [const MeetingId(1)]);
    });

    test('Online collects every online alias', () async {
      final fixture = _Fixture(
        meetings: [
          aMeeting(id: 1, municipality: ''),
          aMeeting(id: 2, municipality: 'Viborg online'),
          aMeeting(id: 3, municipality: 'Aarhus'),
        ],
      );

      final meetings = await fixture.loadedMeetings(
        municipality: const OnlineMunicipality(),
      );

      expect(meetings, hasLength(2));
    });

    test('a failure is shown as failed', () async {
      final fixture = _Fixture(meetingsFetch: _Fetch.failsUntilRetried);

      final state = await fixture.loadMeetings(municipality: _aarhus);

      expect(state, isA<Failed<List<Meeting>>>());
    });

    test('a failure can be retried', () async {
      final fixture = _Fixture(meetingsFetch: _Fetch.failsUntilRetried);
      await fixture.loadMeetings(municipality: _aarhus);

      await fixture.retryMeetings(municipality: _aarhus);

      expect(
        fixture.meetingsOf(municipality: _aarhus),
        isA<Loaded<List<Meeting>>>(),
      );
    });

    test('a result arriving after disposal is dropped', () async {
      final fixture = _Fixture();

      await fixture.leaveBeforeTheAnswer(municipality: _aarhus);

      expect(fixture.busyEnded, hasLength(1));
    });
  });

  group('revisiting a municipality', () {
    test('the first visit shows the meetings', () async {
      final fixture = _Fixture(
        meetings: [aMeeting(id: 1, municipality: 'Aarhus')],
      );

      final seen = await fixture.visitAndLeave(municipality: _aarhus);

      expect(seen, isA<Loaded<List<Meeting>>>());
    });

    test(
      'a revisit starts loading again instead of showing old data',
      () async {
        final fixture = _Fixture(
          meetings: [aMeeting(id: 1, municipality: 'Aarhus')],
        );
        await fixture.visitAndLeave(municipality: _aarhus);
        fixture.holdMeetings();

        final state = fixture.startVisit(municipality: _aarhus);

        expect(state, isA<Loading<List<Meeting>>>());
      },
    );

    test('a revisit fetches the meetings again', () async {
      final fixture = _Fixture(
        meetings: [aMeeting(id: 1, municipality: 'Aarhus')],
      );
      await fixture.visitAndLeave(municipality: _aarhus);
      final gate = fixture.holdMeetings();
      fixture.startVisit(municipality: _aarhus);

      gate.open();
      await fixture.settle();

      expect(fixture.meetingCalls, 2);
    });
  });
}

const NamedMunicipality _aarhus = NamedMunicipality(
  name: MunicipalityName('Aarhus'),
);

enum _Municipalities { withDuplicates, none, failingUntilRetried }

enum _Fetch { succeeds, failsUntilRetried }

final class _Fixture {
  factory _Fixture({
    List<Meeting> meetings = const [],
    _Municipalities municipalities = _Municipalities.withDuplicates,
    _Fetch meetingsFetch = _Fetch.succeeds,
  }) {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.meetingSearch
      ..meetings = switch (meetingsFetch) {
        _Fetch.succeeds => Ok(value: meetings),
        _Fetch.failsUntilRetried => _offline,
      }
      ..municipalities = switch (municipalities) {
        _Municipalities.withDuplicates => Ok(
          value: List.unmodifiable(
            ['Aarhus', 'Aarhus', '', 'København'].map(MunicipalityName.new),
          ),
        ),
        _Municipalities.none => const Ok(value: []),
        _Municipalities.failingUntilRetried => _offline,
      };
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  static const Err<Never, Failure> _offline = Err(
    error: NetworkFailure(detail: 'offline'),
  );

  final TestContainer _harness;

  LoadResult<List<Municipality>> get municipalities =>
      _harness.read(municipalitiesProvider);

  LoadResult<List<Meeting>> meetingsOf({required Municipality municipality}) =>
      _harness.read(municipalityMeetingsProvider(municipality));

  Iterable<BusyStarted> get busyStarted =>
      _harness.events.recordedOf<BusyStarted>();

  Iterable<BusyEnded> get busyEnded => _harness.events.recordedOf<BusyEnded>();

  int get meetingCalls => _harness.meetingSearch.meetingCalls;

  PortGate holdMeetings() => _harness.meetingSearch.holdMeetings();

  Future<LoadResult<List<Municipality>>> loadMunicipalities() =>
      _settled(provider: municipalitiesProvider);

  Future<List<Municipality>> loadedMunicipalities() async =>
      switch (await loadMunicipalities()) {
        Loaded(:final value) => value,
        Loading() || Failed() => throw StateError('not loaded'),
      };

  Future<void> retryMunicipalities() {
    _harness.meetingSearch.municipalities = const Ok(
      value: [MunicipalityName('Aarhus')],
    );
    return _harness.read(municipalitiesProvider.notifier).retry();
  }

  Future<LoadResult<List<Meeting>>> loadMeetings({
    required Municipality municipality,
  }) => _settled(provider: municipalityMeetingsProvider(municipality));

  Future<List<Meeting>> loadedMeetings({
    required Municipality municipality,
  }) async => switch (await loadMeetings(municipality: municipality)) {
    Loaded(:final value) => value,
    Loading() || Failed() => throw StateError('not loaded'),
  };

  Future<void> retryMeetings({required Municipality municipality}) {
    _harness.meetingSearch.meetings = Ok(
      value: [aMeeting(id: 1, municipality: 'Aarhus')],
    );
    return _harness
        .read(municipalityMeetingsProvider(municipality).notifier)
        .retry();
  }

  Future<LoadResult<List<Meeting>>> visitAndLeave({
    required Municipality municipality,
  }) async {
    final visit = _harness.container.listen(
      municipalityMeetingsProvider(municipality),
      (previous, next) {},
    );
    await settle();
    final seen = meetingsOf(municipality: municipality);
    visit.close();
    await Future<void>.delayed(Duration.zero);
    return seen;
  }

  LoadResult<List<Meeting>> startVisit({required Municipality municipality}) {
    final visit = _harness.container.listen(
      municipalityMeetingsProvider(municipality),
      (previous, next) {},
    );
    addTearDown(visit.close);
    return meetingsOf(municipality: municipality);
  }

  Future<void> leaveBeforeTheAnswer({
    required Municipality municipality,
  }) async {
    final gate = holdMeetings();
    final visit = _harness.container.listen(
      municipalityMeetingsProvider(municipality),
      (previous, next) {},
    );
    await Future<void>.delayed(Duration.zero);
    visit.close();
    await Future<void>.delayed(Duration.zero);
    gate.open();
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> settle() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  Future<T> _settled<T>({required ProviderListenable<T> provider}) async {
    final subscription = _harness.container.listen(
      provider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    await settle();
    return _harness.read(provider);
  }
}
