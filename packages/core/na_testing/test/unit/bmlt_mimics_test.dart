@Tags(['unit'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:na_testing/src/generated/recorded_bmlt.dart';

void main() {
  group('Recorded BMLT fixtures', () {
    test('the generated meetings mirror the recorded JSON', () {
      final fixture = _Fixture();

      final recorded = fixture.recorded(
        file: const _WireFile('denmark_meetings.json'),
      );

      expect(recordedDenmarkMeetings, recorded);
    });

    test('the generated municipalities mirror the recorded JSON', () {
      final fixture = _Fixture();

      final names = fixture.recordedMunicipalityNames();

      expect(recordedDenmarkMunicipalities, names);
    });

    test('the generated Danish formats mirror the recorded JSON', () {
      final fixture = _Fixture();

      final recorded = fixture.recorded(
        file: const _WireFile('formats_da.json'),
      );

      expect(recordedFormatsDa, recorded);
    });

    test('the generated English formats mirror the recorded JSON', () {
      final fixture = _Fixture();

      final recorded = fixture.recorded(
        file: const _WireFile('formats_en.json'),
      );

      expect(recordedFormatsEn, recorded);
    });
  });

  group('aMeeting', () {
    test('decodes the recorded row through the boundary reader', () {
      final meeting = aMeeting();

      expect(meeting.id, const MeetingId(115));
      expect(meeting.weekday, Weekday.sunday);
      expect(meeting.municipality.toString(), 'Varde');
      expect(meeting.formatCodes.keys, hasLength(6));
    });

    test('decodes the location lines and the comment', () {
      final meeting = aMeeting();

      expect(meeting.locationLines.map((line) => line.text), [
        'Frivillighuset',
        'Storegade 25B',
        'Varde',
        '6800 Varde',
      ]);
      expect(
        meeting.comment,
        const Comment(text: CommentText('Dyr er ikke tilladt i lokalerne')),
      );
    });

    test('builder overrides reach the domain value', () {
      final meeting = aMeeting(
        id: 7,
        weekday: Weekday.friday,
        startTime: '18:30:00',
        virtualLink: 'https://zoom.example/j/9',
        phoneMeeting: '+45 1',
        busLines: 'Bus Lines#@-@#5C',
      );

      expect(meeting.id, const MeetingId(7));
      expect(meeting.weekday, Weekday.friday);
      expect(
        meeting.start,
        const LocalTime(hour: HourOfDay(18), minute: MinuteOfHour(30)),
      );
      expect(meeting.actions, hasLength(2));
      expect(meeting.transitLines.single.lines, const TransitLines('5C'));
    });

    test('a malformed builder row fails loudly', () {
      expect(() => aMeeting(startTime: 'x'), throwsArgumentError);
    });
  });

  group('format builders', () {
    test('a format row decodes through the codec', () {
      expect(aMeetingFormatRow().key, const FormatKey('ÅM'));
      expect(
        aMeetingFormatRow(language: 'en').language,
        FormatLanguageCode.english,
      );
    });

    test('all recorded format rows decode', () {
      expect(recordedFormatRows(), hasLength(54));
    });

    test('the DTO builders carry their values', () {
      expect(aBmltFormatDto(id: 1).id, '1');
      expect(aBmltMunicipalityDto().toJson(), {
        'location_municipality': 'Varde',
      });
    });
  });

  group('BmltServerMimic recorded rows', () {
    test('serves the recorded meetings', () async {
      final fixture = _Fixture();

      final rows = await fixture.rowCountAt(query: _allMeetings);

      expect(rows, const RowCount(3));
    });

    test('serves the recorded municipalities', () async {
      final fixture = _Fixture();

      final rows = await fixture.rowCountAt(query: _municipalities);

      expect(rows, const RowCount(168));
    });

    test('serves the recorded Danish formats', () async {
      final fixture = _Fixture();

      final rows = await fixture.rowCountAt(query: _danishFormats);

      expect(rows, const RowCount(29));
    });

    test('serves the recorded English formats', () async {
      final fixture = _Fixture();

      final rows = await fixture.rowCountAt(query: _englishFormats);

      expect(rows, const RowCount(25));
    });

    test('records every URI', () async {
      final fixture = _Fixture();

      await fixture.get(query: _allMeetings);
      await fixture.get(query: _municipalities);
      await fixture.get(query: _danishFormats);
      await fixture.get(query: _englishFormats);

      expect(fixture.server.requests, hasLength(4));
      expect(
        fixture.server
            .requestsTo(endpoint: BmltEndpoint.formatsEnglish)
            .single
            .toString(),
        _englishFormats.value,
      );
    });
  });

  group('BmltServerMimic replies', () {
    test('answers {} for no results', () async {
      final fixture = _Fixture(
        serving: const {BmltEndpoint.meetings: BmltNoResults()},
      );

      final empty = await fixture.get(query: _anySearch);

      expect(empty.data, '{}');
    });

    test('answers 404 for an unknown query', () async {
      final fixture = _Fixture();

      final response = fixture.get(query: _serviceBodies);

      await expectLater(
        response,
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'status',
            404,
          ),
        ),
      );
    });

    test('fails as a server error', () async {
      final fixture = _Fixture(
        serving: const {
          BmltEndpoint.meetings: BmltServerError(statusCode: 503),
        },
      );

      final response = fixture.get(query: _anySearch);

      await expectLater(
        response,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.badResponse,
          ),
        ),
      );
    });

    test('fails as unreachable', () async {
      final fixture = _Fixture(
        serving: const {BmltEndpoint.municipalities: BmltUnreachable()},
      );

      final response = fixture.get(query: _municipalities);

      await expectLater(
        response,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
    });

    test('answers with a malformed body', () async {
      final fixture = _Fixture(
        serving: const {BmltEndpoint.formatsDanish: BmltMalformed()},
      );

      final malformed = await fixture.get(query: _danishFormats);

      expect(malformed.data, '<html>');
    });
  });

  group('BmltServerMimic holding', () {
    test('a held endpoint answers only after release', () async {
      final fixture = _Fixture();
      final held = fixture.server.hold(endpoint: BmltEndpoint.meetings);
      var answered = 0;
      final pending = fixture
          .get(query: _anySearch)
          .then((response) => answered += 1);

      await Future<void>.delayed(Duration.zero);
      final before = answered;
      held.release();
      await pending;

      expect(before, 0);
      expect(answered, 1);
    });
  });

  group('MeetingSearchMimic', () {
    test('serves the recorded meetings', () async {
      final fixture = _Fixture();

      final meetings = await fixture.search.denmarkMeetings();

      expect(
        (meetings as Ok<List<Meeting>, Failure>).value,
        hasLength(3),
      );
    });

    test('serves the recorded municipalities', () async {
      final fixture = _Fixture();

      final municipalities = await fixture.search.denmarkMunicipalities();

      expect(
        (municipalities as Ok<List<MunicipalityName>, Failure>).value,
        hasLength(168),
      );
    });

    test('counts calls', () async {
      final fixture = _Fixture();

      await fixture.search.denmarkMeetings();
      await fixture.search.denmarkMeetings();
      await fixture.search.denmarkMunicipalities();

      expect(fixture.search.meetingCalls, 2);
      expect(fixture.search.municipalityCalls, 1);
    });

    test('a held meetings search waits for the gate', () async {
      final fixture = _Fixture();
      final gate = fixture.search.holdMeetings();
      var done = 0;
      final pending = fixture.search.denmarkMeetings().then(
        (outcome) => done += 1,
      );

      await Future<void>.delayed(Duration.zero);
      final before = done;
      gate.open();
      await pending;

      expect(before, 0);
      expect(done, 1);
    });

    test('a held municipality search answers once opened', () async {
      final fixture = _Fixture();
      final gate = fixture.search.holdMunicipalities();
      final held = fixture.search.denmarkMunicipalities();

      gate.open();

      await expectLater(held, completes);
    });
  });

  group('MeetingFormatsMimic', () {
    test('serves the recorded rows once the hold opens', () async {
      final fixture = _Fixture();
      final gate = fixture.formats.hold();
      final pending = fixture.formats.formatRows();

      gate.open();

      expect(
        (await pending as Ok<List<FormatRow>, Failure>).value,
        hasLength(54),
      );
      expect(fixture.formats.calls, 1);
    });
  });

  group('TestContainer', () {
    test('binds the search mimic', () {
      final fixture = _Fixture();

      expect(
        fixture.harness.read(meetingSearchPortProvider),
        same(fixture.harness.meetingSearch),
      );
    });

    test('binds the formats mimic', () {
      final fixture = _Fixture();

      expect(
        fixture.harness.read(meetingFormatsPortProvider),
        same(fixture.harness.meetingFormats),
      );
    });
  });
}

extension type const _Query(String value) {}

extension type const _WireFile(String name) {}

const _Query _allMeetings = _Query(
  'https://denmark.example/json/?switcher=GetSearchResults'
  '&sort_keys=weekday_tinyint,start_time',
);

const _Query _municipalities = _Query(
  'https://denmark.example/json/?switcher=GetSearchResults'
  '&data_field_key=location_municipality',
);

const _Query _danishFormats = _Query(
  'https://denmark.example/json/?switcher=GetFormats&lang_enum=da',
);

const _Query _englishFormats = _Query(
  'https://denmark.example/json/?switcher=GetFormats&lang_enum=en',
);

const _Query _anySearch = _Query(
  'https://denmark.example/json/?switcher=GetSearchResults',
);

const _Query _serviceBodies = _Query(
  'https://denmark.example/json/?switcher=GetServiceBodies',
);

final class _Fixture {
  factory _Fixture({Map<BmltEndpoint, BmltReply> serving = const {}}) {
    final server = BmltServerMimic();
    serving.forEach(
      (endpoint, reply) => server.serve(endpoint: endpoint, reply: reply),
    );
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    return _Fixture._(
      server: server,
      dio: Dio()..httpClientAdapter = server,
      harness: harness,
    );
  }

  _Fixture._({
    required this.server,
    required Dio dio,
    required this.harness,
  }) : _dio = dio;

  final BmltServerMimic server;
  final Dio _dio;
  final TestContainer harness;
  final MeetingSearchMimic search = MeetingSearchMimic.recorded();
  final MeetingFormatsMimic formats = MeetingFormatsMimic.recorded();

  Future<Response<String>> get({required _Query query}) =>
      _dio.get<String>(query.value);

  Future<RowCount> rowCountAt({required _Query query}) async =>
      switch (jsonDecode((await get(query: query)).data ?? '')) {
        final List<Object?> rows => RowCount(rows.length),
        final Object? other => fail('not a list: $other'),
      };

  List<Object?> recorded({required _WireFile file}) =>
      switch (jsonDecode(_read(file: file))) {
        final List<Object?> rows => rows,
        final Object? other => fail('not a list: $other'),
      };

  Iterable<String> recordedMunicipalityNames() =>
      recorded(file: const _WireFile('denmark_municipalities.json')).map(
        (row) => switch (row) {
          {'location_municipality': final String name} => name,
          Object() || null => fail('not a municipality row: $row'),
        },
      );

  String _read({required _WireFile file}) => File(
    '${RepoAssetBundle.locate().repoRoot.path}'
    '/packages/core/na_testing/fixtures/wire/bmlt/${file.name}',
  ).readAsStringSync();
}
