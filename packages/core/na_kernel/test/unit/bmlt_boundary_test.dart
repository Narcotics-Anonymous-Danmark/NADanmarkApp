@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/meetings.dart';

void main() {
  group('a recorded in-person meeting', () {
    test('decodes its id and name', () {
      final meeting = recordedMeetings().first;

      expect(meeting.id, const MeetingId(115));
      expect(meeting.name, const MeetingName('Traditionerne tro'));
    });

    test('decodes its weekday and times', () {
      final meeting = recordedMeetings().first;

      expect(meeting.weekday, Weekday.sunday);
      expect(meeting.times.toString(), '11:00 - 12:00');
    });

    test('decodes its format codes', () {
      final meeting = recordedMeetings().first;

      expect(meeting.formatCodes.keys, hasLength(6));
      expect(meeting.formatCodes.sharedIds.first, const FormatId(4));
    });

    test('comes from Denmark', () {
      final meeting = recordedMeetings().first;

      expect(meeting.origin, MeetingOrigin.denmark);
    });

    test('decodes its location', () {
      final meeting = recordedMeetings().first;

      expect(
        meeting.location,
        const Mapped(
          point: GeoPoint(
            latitude: Latitude(55.6201832),
            longitude: Longitude(8.4830404),
          ),
        ),
      );
    });

    test('is in person with location lines', () {
      final meeting = recordedMeetings().first;

      expect(meeting.venue, const InPerson());
      expect(meeting.locationLines, isNotEmpty);
    });
  });

  group('a recorded virtual meeting', () {
    test('has a link', () {
      final meeting = recordedMeetings()[1];

      expect(
        meeting.virtualLink,
        aVirtualLink(url: 'https://zoom.example/j/123456789'),
      );
      expect(meeting.venue, isA<Virtual>());
    });

    test('belongs to Online without location lines', () {
      final meeting = recordedMeetings()[1];

      expect(meeting.municipality, const OnlineMunicipality());
      expect(meeting.locationLines, isEmpty);
    });
  });

  group('BMLT meeting rows', () {
    test('a recorded bus line loses its BMLT prefix', () {
      expect(recordedMeetings()[2].transitLines, [
        const TransitLine(
          kind: TransitKind.bus,
          lines: TransitLines('Dørene åbnes KL.16:00'),
        ),
      ]);
    });

    test('values are trimmed', () {
      final fixture = _Fixture();

      final meeting = fixture.meetingFrom(dto: _paddedRow);

      expect(meeting.name, const MeetingName('Møde'));
      expect(meeting.locationLines, [const LocationLine('8000')]);
      expect(meeting.comment, const Comment(text: CommentText('Husk')));
    });

    test('blank values are absent', () {
      final fixture = _Fixture();

      final meeting = fixture.meetingFrom(dto: _paddedRow);

      expect(meeting.dialIn, const NoDialIn());
      expect(meeting.duration, Duration.zero);
    });

    test('another root and no coordinates is an unmapped online meeting', () {
      final fixture = _Fixture();

      final meeting = fixture.meetingFrom(dto: _paddedRow);

      expect(meeting.origin, MeetingOrigin.otherRoot);
      expect(meeting.location, const Unmapped());
      expect(meeting.municipality, const OnlineMunicipality());
    });

    test('a root server id marks an aggregated Danish meeting', () {
      final fixture = _Fixture();

      final meeting = fixture.meetingFrom(dto: _aggregatedRow);

      expect(meeting.origin, MeetingOrigin.denmarkAggregated);
    });

    test('a phone meeting number is a dial-in', () {
      final fixture = _Fixture();

      final meeting = fixture.meetingFrom(dto: _aggregatedRow);

      expect(
        meeting.dialIn,
        const DialInNumber(number: PhoneNumber('+45 1')),
      );
    });

    test('numbers on the wire are read as text', () {
      final fixture = _Fixture();

      final dtos = fixture.valueOf(
        outcome: wire.rows(
          json: [
            {'id_bigint': 9, 'weekday_tinyint': 3, 'start_time': '08:00'},
          ],
          fromJson: BmltMeetingDto.fromJson,
          context: 'meetings',
        ),
      );

      expect(fixture.meetingFrom(dto: dtos.single).id, const MeetingId(9));
    });

    test('an empty object is no meetings', () {
      final fixture = _Fixture();

      final meetings = fixture.valueOf(
        outcome: mapper.meetings(json: <String, Object?>{}),
      );

      expect(meetings, isEmpty);
    });

    test('malformed rows are skipped', () {
      final fixture = _Fixture();

      final meetings = fixture.valueOf(
        outcome: mapper.meetings(
          json: [
            {'id_bigint': 'x'},
            {'id_bigint': '1', 'weekday_tinyint': '9', 'start_time': '10:00'},
            {'id_bigint': '2', 'weekday_tinyint': '2', 'start_time': '25:00'},
            'not a row',
            {'id_bigint': '3', 'weekday_tinyint': '2', 'start_time': '10:00'},
          ],
        ),
      );

      expect(meetings.map((meeting) => meeting.id), [const MeetingId(3)]);
    });

    test('text is a decode failure', () {
      expect(
        mapper.meetings(json: 'oops'),
        isA<Err<List<Meeting>, DecodeFailure>>(),
      );
    });

    test('a non-empty object is a decode failure', () {
      expect(
        mapper.meetings(json: {'error': 'x'}),
        isA<Err<List<Meeting>, DecodeFailure>>(),
      );
    });

    test('the recorded municipality rows decode in server order', () {
      final names = recordedMunicipalities();

      expect(names, hasLength(168));
      expect(names.first, const MunicipalityName('2300 københavn s'));
    });
  });

  group('lenient text', () {
    test('accepts text', () {
      expect(_text.fromJson('a'), 'a');
    });

    test('accepts numbers', () {
      expect(_text.fromJson(7), '7');
      expect(_text.fromJson(40.0), '40');
      expect(_text.fromJson(2.5), '2.5');
    });

    test('rejects other values', () {
      expect(_text.fromJson(true), isNull);
    });

    test('writes text', () {
      expect(_text.toJson('a'), 'a');
    });
  });

  group('lenient int', () {
    test('accepts integers and whole doubles', () {
      expect(_number.fromJson(3), 3);
      expect(_number.fromJson(4.0), 4);
    });

    test('accepts digits', () {
      expect(_number.fromJson(' 5 '), 5);
    });

    test('rejects fractions and other text', () {
      expect(_number.fromJson(4.5), isNull);
      expect(_number.fromJson('x'), isNull);
    });

    test('writes integers', () {
      expect(_number.toJson(6), 6);
    });
  });

  group('wire decoding', () {
    test('a strict list of decodable rows decodes', () {
      expect(
        wire.list(
          json: [
            {'id': '1'},
          ],
          fromJson: BmltFormatDto.fromJson,
          context: 'x',
        ),
        isA<Ok<List<BmltFormatDto>, DecodeFailure>>(),
      );
    });

    test('a strict list fails on an empty list', () {
      expect(
        wire.list(
          json: const <Object?>[],
          fromJson: BmltFormatDto.fromJson,
          context: 'x',
        ),
        isA<Err<List<BmltFormatDto>, DecodeFailure>>(),
      );
    });

    test('a strict list fails on an object', () {
      expect(
        wire.list(
          json: const <String, Object?>{},
          fromJson: BmltFormatDto.fromJson,
          context: 'x',
        ),
        isA<Err<List<BmltFormatDto>, DecodeFailure>>(),
      );
    });

    test('a strict list fails on a non-object row', () {
      expect(
        wire.list(
          json: const [
            {'id': '1'},
            3,
          ],
          fromJson: BmltFormatDto.fromJson,
          context: 'x',
        ),
        isA<Err<List<BmltFormatDto>, DecodeFailure>>(),
      );
    });

    test('malformed text is a decode failure', () {
      expect(
        wire.parse(text: '{', context: 'x'),
        isA<Err<Object?, DecodeFailure>>(),
      );
    });

    test('a number is not an object', () {
      expect(
        wire.object(json: 3, fromJson: BmltFormatDto.fromJson, context: 'x'),
        isA<Err<BmltFormatDto, DecodeFailure>>(),
      );
    });

    test('a wrongly shaped object is a decode failure', () {
      expect(
        wire.object(
          json: {'formats': 'not a list'},
          fromJson: FormatsCacheDto.fromJson,
          context: 'x',
        ),
        isA<Err<FormatsCacheDto, DecodeFailure>>(),
      );
    });
  });

  group('GetFormats rows and the cache', () {
    test('the recorded Danish rows decode', () {
      final rows = recordedFormatRows();

      expect(
        rows.where((row) => row.language == FormatLanguageCode.danish),
        hasLength(29),
      );
    });

    test('the recorded English rows decode', () {
      final rows = recordedFormatRows();

      expect(
        rows.where((row) => row.language == FormatLanguageCode.english),
        hasLength(25),
      );
    });

    test('rows without a numeric id are skipped', () {
      final fixture = _Fixture();

      final rows = fixture.valueOf(
        outcome: mapper.formatRows(
          json: [
            {'key_string': 'A'},
            {'id': 'x', 'key_string': 'B'},
            {'id': 1, 'key_string': 'C'},
          ],
        ),
      );

      expect(rows.single.key, const FormatKey('C'));
    });

    test('a snapshot survives an encode and decode round trip unchanged', () {
      final snapshot = FormatsSnapshot(
        fetchedAt: Instant(DateTime.utc(2026, 9, 10, 12)),
        rows: recordedFormatRows(),
      );

      final text = _codec.encode(snapshot: snapshot);

      expect(
        _codec.decode(text: text),
        Ok<FormatsSnapshot, DecodeFailure>(value: snapshot),
      );
    });

    test('a malformed cache is a decode failure', () {
      for (final text in const [
        'nope',
        '[]',
        '{"fetchedAt":"x","formats":[]}',
      ]) {
        expect(
          _codec.decode(text: text),
          isA<Err<FormatsSnapshot, DecodeFailure>>(),
        );
      }
    });

    test('a snapshot is fresh within seven days', () {
      expect(
        _emptySnapshot.freshnessAt(
          now: _fetchedAt.plus(duration: const Duration(days: 3)),
        ),
        SnapshotFreshness.fresh,
      );
    });

    test('a snapshot is stale after seven days', () {
      expect(
        _emptySnapshot.freshnessAt(
          now: _fetchedAt.plus(duration: const Duration(days: 7)),
        ),
        SnapshotFreshness.stale,
      );
    });
  });

  group('Legacy meeting formats cache', () {
    test('a cache with rows becomes a snapshot', () {
      final import = _legacy.translate(
        cache: const FormatsCacheDto(
          fetchedAt: 1757500000000,
          formats: [_formatRow],
        ),
      );

      final snapshot = switch (import) {
        ImportFormatsCache(:final snapshot) => snapshot,
        SkipFormatsCache() => fail('skipped'),
      };

      expect(snapshot.fetchedAt.epochMilliseconds, 1757500000000);
      expect(snapshot.rows.single.key, const FormatKey('ÅM'));
    });

    test('an empty cache is skipped', () {
      expect(
        _legacy.translate(
          cache: const FormatsCacheDto(fetchedAt: 1, formats: []),
        ),
        const SkipFormatsCache(),
      );
    });

    test('a cache without a fetch time is skipped', () {
      expect(
        _legacy.translate(cache: const FormatsCacheDto(formats: [_formatRow])),
        const SkipFormatsCache(),
      );
    });

    test('the dump reads the cache as an object', () {
      final dump = LegacyStoreDumpDto.fromJson(_cacheAsObject);

      expect(dump.meetingFormatsV1?.formats, hasLength(1));
      expect(dump.searchRange, '30');
    });

    test('the dump reads the cache as a JSON string', () {
      final dump = LegacyStoreDumpDto.fromJson(const {
        'meeting_formats_v1': '{"fetchedAt":1,"formats":[{"id":"1"}]}',
      });

      expect(dump.meetingFormatsV1?.fetchedAt, 1);
    });

    test('the dump drops a cache that is neither', () {
      final dump = LegacyStoreDumpDto.fromJson(const {
        'meeting_formats_v1': 'nope',
      });

      expect(dump.meetingFormatsV1, isNull);
    });

    test('the dump survives a JSON round trip', () {
      final dump = LegacyStoreDumpDto.fromJson(_cacheAsObject);

      expect(dump, LegacyStoreDumpDto.fromJson(dump.toJson()));
    });

    test('the dump describes its cache', () {
      final dump = LegacyStoreDumpDto.fromJson(_cacheAsObject);

      expect(dump.toString(), contains('meeting_formats_v1'));
    });
  });

  group('Busy events', () {
    test('busy started events reach their subscribers', () async {
      final fixture = _Fixture();
      final started = fixture.bus.on<BusyStarted>().first;

      fixture.publishFindingMeetings();

      expect((await started).activity, BusyActivity.findingMeetings);
    });

    test('busy ended events reach their subscribers', () async {
      final fixture = _Fixture();
      final ended = fixture.bus.on<BusyEnded>().first;

      fixture.publishFindingMeetings();

      expect((await ended).activity, BusyActivity.findingMeetings);
    });

    test('the tracker returns the result of the work', () async {
      final fixture = _Fixture();

      final result = await fixture.tracker.track(
        activity: BusyActivity.findingMeetings,
        work: () async => 42,
      );

      expect(result, 42);
    });

    test('the tracker passes on a failure of the work', () async {
      final fixture = _Fixture();

      final tracked = fixture.tracker.track<int>(
        activity: BusyActivity.findingMeetings,
        work: () async => throw StateError('offline'),
      );

      await expectLater(tracked, throwsStateError);
    });

    test('the tracker brackets work with started and ended', () async {
      final fixture = _Fixture();

      await fixture.tracker.track(
        activity: BusyActivity.findingMeetings,
        work: () async => 42,
      );
      await expectLater(
        fixture.tracker.track<int>(
          activity: BusyActivity.findingMeetings,
          work: () async => throw StateError('offline'),
        ),
        throwsStateError,
      );

      expect(await fixture.published(), [
        isA<BusyStarted>(),
        isA<BusyEnded>(),
        isA<BusyStarted>(),
        isA<BusyEnded>(),
      ]);
    });
  });
}

const FormatsCacheCodec _codec = FormatsCacheCodec();

const LegacyMeetingFormatsTranslator _legacy = LegacyMeetingFormatsTranslator();

const LenientText _text = LenientText();

const LenientInt _number = LenientInt();

const BmltFormatDto _formatRow = BmltFormatDto(
  id: '17',
  keyString: 'ÅM',
  lang: 'da',
);

const BmltMeetingDto _paddedRow = BmltMeetingDto(
  idBigint: '7',
  weekdayTinyint: '2',
  startTime: '19:00:00',
  durationTime: '',
  meetingName: '  Møde  ',
  locationStreet: '  ',
  locationPostalCode1: ' 8000 ',
  comments: ' Husk ',
  phoneMeetingNumber: ' ',
  rootServerUri: 'https://tomato.example',
  latitude: '0',
  longitude: '0',
);

const BmltMeetingDto _aggregatedRow = BmltMeetingDto(
  idBigint: '8',
  weekdayTinyint: '1',
  startTime: '10:00',
  rootServerUri: 'https://www.nadanmark.dk/main_server',
  rootServerId: '12',
  phoneMeetingNumber: '+45 1',
);

const WireObject _cacheAsObject = {
  'meeting_formats_v1': {
    'fetchedAt': 1,
    'formats': [
      {'id': '1'},
    ],
  },
  'searchRange': 30,
};

final Instant _fetchedAt = Instant(DateTime.utc(2026, 9, 10));

final FormatsSnapshot _emptySnapshot = FormatsSnapshot(
  fetchedAt: _fetchedAt,
  rows: const [],
);

final class _Fixture {
  factory _Fixture() {
    final bus = BroadcastEventBus();
    final seen = <DomainEvent>[];
    final subscription = bus.all.listen(seen.add);
    addTearDown(() async {
      await subscription.cancel();
      await bus.dispose();
    });
    return _Fixture._(bus: bus, seen: seen);
  }

  _Fixture._({required this.bus, required List<DomainEvent> seen})
    : _seen = seen,
      tracker = BusyTracker(bus: bus);

  final BroadcastEventBus bus;
  final BusyTracker tracker;
  final List<DomainEvent> _seen;

  Meeting meetingFrom({required BmltMeetingDto dto}) =>
      valueOf(outcome: mapper.meeting(dto: dto));

  T valueOf<T>({required Outcome<T, DecodeFailure> outcome}) =>
      switch (outcome) {
        Ok(:final value) => value,
        Err(:final error) => fail('$error'),
      };

  void publishFindingMeetings() => bus
    ..publish(event: const BusyStarted(activity: BusyActivity.findingMeetings))
    ..publish(event: const BusyEnded(activity: BusyActivity.findingMeetings));

  Future<List<DomainEvent>> published() async {
    await pumpEventQueue();
    return List.unmodifiable(_seen);
  }
}
