@Tags(['unit'])
library;

import 'dart:convert';

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('SpeaksMapper', () {
    test('groups and entries map to feed values tagged with the language', () {
      const fixture = _Fixture();

      final groups = fixture.groupsOf(
        body: const _Body('''
        [{"title": "KOKNA - København", "speaks": [
          {"name": "Hovedspeak Sigi", "location": "KOKNA 30",
           "year": "2026", "audioUrl": " https://audio.test/a.mp3 "}
        ]}]'''),
      );

      expect(groups, [
        FeedGroup(
          title: const FeedText('KOKNA - København'),
          language: SpeakLanguage.english,
          entries: [
            FeedEntry(
              id: const PlaylistId('https://audio.test/a.mp3'),
              url: AudioUrl(Uri.parse('https://audio.test/a.mp3')),
              name: const FeedText('Hovedspeak Sigi'),
              location: const FeedText('KOKNA 30'),
              year: const FeedText('2026'),
            ),
          ],
        ),
      ]);
    });

    test('a numeric year reads as text', () {
      const fixture = _Fixture();

      final group = fixture.groupsOf(body: _sparse).single;

      expect(group.entries.single.year, const FeedText('2015'));
    });

    test('missing fields read as empty', () {
      const fixture = _Fixture();

      final group = fixture.groupsOf(body: _sparse).single;

      expect(group.title, const FeedText(''));
      expect(group.entries.single.name, const FeedText(''));
      expect(group.entries.single.location, const FeedText(''));
    });

    test('a URL with spaces keeps its raw id', () {
      const fixture = _Fixture();

      final entry = fixture.groupsOf(body: _spaced).single.entries.single;

      expect(entry.id, const PlaylistId('https://audio.test/KOKNA 30.wav'));
    });

    test('a URL with spaces plays encoded', () {
      const fixture = _Fixture();

      final entry = fixture.groupsOf(body: _spaced).single.entries.single;

      expect(entry.url.uri.toString(), 'https://audio.test/KOKNA%2030.wav');
    });

    test('entries without an absolute audio URL are dropped', () {
      const fixture = _Fixture();

      final entries = fixture
          .groupsOf(
            body: const _Body('''
        [{"speaks": [
          {"audioUrl": ""}, {"name": "no url"}, {"audioUrl": "/relative.mp3"},
          {"audioUrl": "ftp://audio.test/a.mp3"},
          {"audioUrl": "http://audio.test/ok.mp3"}
        ]}]'''),
          )
          .single
          .entries;

      expect(entries.map((entry) => entry.id), const [
        PlaylistId('http://audio.test/ok.mp3'),
      ]);
    });

    test('a group that does not decode is dropped', () {
      const fixture = _Fixture();

      final groups = fixture.groupsOf(body: _partlyBroken);

      expect(groups.map((group) => group.title), const [FeedText('Good')]);
    });

    test('a group without speaks has no entries', () {
      const fixture = _Fixture();

      final groups = fixture.groupsOf(body: _partlyBroken);

      expect(groups.single.entries, isEmpty);
    });

    test('an empty object is an empty feed', () {
      const fixture = _Fixture();

      expect(fixture.groupsOf(body: const _Body('{}')), isEmpty);
    });

    test('text is a decode failure', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(body: const _Body('"text"')),
        isA<Err<List<FeedGroup>, DecodeFailure>>(),
      );
    });

    test('an error object is a decode failure', () {
      const fixture = _Fixture();

      expect(
        fixture.decode(body: const _Body('{"code": "rest_forbidden"}')),
        isA<Err<List<FeedGroup>, DecodeFailure>>(),
      );
    });

    test('dtos round trip through toJson', () {
      const dto = SpeakGroupDto(
        title: 'KOKNA',
        speaks: [SpeakEntryDto(name: 'Anna', audioUrl: 'https://a.test/a')],
      );

      final again = SpeakGroupDto.fromJson(
        jsonDecode(jsonEncode(dto.toJson())) as WireObject,
      );

      expect(again.title, 'KOKNA');
      expect(again.speaks?.single.name, 'Anna');
      expect(again.speaks?.single.audioUrl, 'https://a.test/a');
    });
  });
}

extension type const _Body(String json) {}

const _Body _sparse = _Body('''
  [{"speaks": [{"year": 2015, "audioUrl": "https://audio.test/a.mp3"}]}]
''');

const _Body _spaced = _Body('''
  [{"speaks": [{"audioUrl": "https://audio.test/KOKNA 30.wav"}]}]
''');

const _Body _partlyBroken = _Body('''
  ["text", {"title": "Bad", "speaks": "nope"}, {"title": "Good"}]
''');

final class _Fixture {
  const _Fixture();

  static const SpeaksMapper _mapper = SpeaksMapper();

  Outcome<List<FeedGroup>, DecodeFailure> decode({required _Body body}) =>
      _mapper.groups(
        json: jsonDecode(body.json),
        language: SpeakLanguage.english,
      );

  List<FeedGroup> groupsOf({required _Body body}) =>
      switch (decode(body: body)) {
        Ok(:final value) => value,
        Err(:final error) => throw StateError('$error'),
      };
}
