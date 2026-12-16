@Tags(['unit'])
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('sample speaks', () {
    test('the sample catalogue has twelve speaks', () {
      expect(sampleSpeakCatalog().speaks, hasLength(12));
    });

    test('the sample catalogue has five conventions in order', () {
      final catalog = sampleSpeakCatalog();

      expect(catalog.conventions.map((convention) => convention.label), const [
        ConventionLabel('KOKNA'),
        ConventionLabel('Konvent-camp Skanderborg'),
        ConventionLabel('Viborg online møder'),
        ConventionLabel('Blandede speak'),
        ConventionLabel('ECCNA'),
      ]);
    });

    test('a sample speak is found by slug', () {
      final speak = sampleSpeakAt(
        slug: const SpeakSlug('kokna-30-hovedspeak-sigi'),
      );

      expect(speak.title, const SpeakerTitle(name: SpeakerName('Sigi')));
    });

    test('many speaks are numbered and spread over thirty years', () {
      final groups = manySpeaks(count: const RowCount(40));

      expect(groups.single.speaks, hasLength(40));
      expect(groups.single.speaks?.first.name, 'Speaker 000');
      expect(groups.single.speaks?.last.year, '1999');
    });

    test('builders default to one speak', () {
      expect(aSpeakGroupDto().speaks, hasLength(1));
      expect(aSpeakEntryDto().audioUrl, 'https://audio.test/speaks/anna.mp3');
    });
  });

  group('SpeaksFeedMimic', () {
    test('serves the sample per language and counts loads', () async {
      final mimic = SpeaksFeedMimic.sample();

      final danish = await mimic.feed(language: SpeakLanguage.danish);

      expect((danish as Ok<List<FeedGroup>, Failure>).value, hasLength(4));
      expect(mimic.loads, const CallCount(1));
    });

    test('fails both feeds', () async {
      final mimic = SpeaksFeedMimic.sample()..failBoth();

      final english = await mimic.feed(language: SpeakLanguage.english);

      expect(
        english,
        const Err<List<FeedGroup>, Failure>(
          error: NetworkFailure(detail: 'en'),
        ),
      );
    });

    test('a served outcome replaces a failure', () async {
      final mimic = SpeaksFeedMimic.sample()
        ..failBoth()
        ..serve(
          language: SpeakLanguage.english,
          outcome: const Ok(value: []),
        );

      final english = await mimic.feed(language: SpeakLanguage.english);

      expect(english, const Ok<List<FeedGroup>, Failure>(value: []));
    });

    test('a held feed answers only after release', () async {
      final mimic = SpeaksFeedMimic.sample();
      final hold = mimic.hold(language: SpeakLanguage.danish);
      final answered = <SpeakLanguage>[];
      unawaited(
        mimic
            .feed(language: SpeakLanguage.danish)
            .then((feed) => answered.add(SpeakLanguage.danish)),
      );

      await Future<void>.delayed(Duration.zero);
      final before = List.of(answered);
      hold.release();
      await Future<void>.delayed(Duration.zero);

      expect(before, isEmpty);
      expect(answered, [SpeakLanguage.danish]);
    });
  });

  group('WordPressMimic authorisation', () {
    test('serves the sample feed to authorised requests', () async {
      final fixture = _Fixture();

      final reply = await fixture.getFeed(language: SpeakLanguage.english);

      expect(reply.statusCode, 200);
      expect(reply.data, contains('Main speak John'));
    });

    test('records an authorised request', () async {
      final fixture = _Fixture();

      await fixture.getFeed(language: SpeakLanguage.english);

      expect(
        fixture.mimic.requestsFor(language: SpeakLanguage.english).single,
        isA<WordPressRequest>().having(
          (request) => request.authorisation,
          'authorisation',
          Authorisation.accepted,
        ),
      );
    });

    test('rejects wrong credentials with 401', () async {
      final fixture = _Fixture();

      final wrong = await fixture.getFeed(
        language: SpeakLanguage.danish,
        credentials: const MimicCredentials('test:nope'),
      );

      expect(wrong.statusCode, 401);
    });

    test('rejects missing credentials with 401', () async {
      final fixture = _Fixture();

      final missing = await fixture.getWithoutCredentials(
        url: _danishWithoutCredentials,
      );

      expect(missing.statusCode, 401);
    });

    test('records rejected and missing credentials', () async {
      final fixture = _Fixture();

      await fixture.getFeed(
        language: SpeakLanguage.danish,
        credentials: const MimicCredentials('test:nope'),
      );
      await fixture.getWithoutCredentials(url: _danishWithoutCredentials);

      expect(fixture.mimic.requests.map((request) => request.authorisation), [
        Authorisation.rejected,
        Authorisation.missing,
      ]);
    });

    test('unknown routes are 404', () async {
      final fixture = _Fixture();

      final reply = await fixture.getWithoutCredentials(
        url: const _Url('https://wp.test/wp-json/wp/v2/calendar'),
      );

      expect(reply.statusCode, 404);
    });
  });

  group('WordPressMimic replies', () {
    test('replies with a server error', () async {
      final fixture = _Fixture(
        serving: const {
          SpeakLanguage.danish: WordPressError(status: HttpStatus(500)),
        },
      );

      final reply = await fixture.getFeed(language: SpeakLanguage.danish);

      expect(reply.statusCode, 500);
    });

    test('replies with a malformed body', () async {
      final fixture = _Fixture(
        serving: const {SpeakLanguage.english: WordPressMalformed()},
      );

      final reply = await fixture.getFeed(language: SpeakLanguage.english);

      expect(reply.data, '<html>');
    });

    test('replies with an empty object', () async {
      final fixture = _Fixture(
        serving: const {
          SpeakLanguage.danish: WordPressError(status: HttpStatus(500)),
        },
        both: _Both.emptyObject,
      );

      final reply = await fixture.getFeed(language: SpeakLanguage.danish);

      expect(reply.data, '{}');
    });

    test('an unreachable server fails the connection', () async {
      final fixture = _Fixture(
        serving: const {SpeakLanguage.danish: WordPressUnreachable()},
      );

      final reply = fixture.getFeed(language: SpeakLanguage.danish);

      await expectLater(reply, throwsA(isA<DioException>()));
    });

    test('a held reply answers after release', () async {
      final fixture = _Fixture();
      final held = fixture.mimic.hold(language: SpeakLanguage.danish);
      final reply = fixture.getFeed(language: SpeakLanguage.danish);

      held.release();

      expect((await reply).data, contains('Hovedspeak Sigi'));
    });
  });
}

extension type const _Url(String value) {}

const _Url _danishWithoutCredentials = _Url(
  'https://wp.test/wp-json/wp/v2/speaks?excerpt[]=NA-SPEAKS-DK',
);

enum _Both { perLanguage, emptyObject }

final class _Fixture {
  factory _Fixture({
    Map<SpeakLanguage, WordPressReply> serving = const {},
    _Both both = _Both.perLanguage,
  }) {
    final mimic = WordPressMimic();
    serving.forEach(
      (language, reply) => mimic.serve(language: language, reply: reply),
    );
    switch (both) {
      case _Both.perLanguage:
        break;
      case _Both.emptyObject:
        mimic.serveBoth(reply: const WordPressEmptyObject());
    }
    return _Fixture._(mimic: mimic, dio: Dio()..httpClientAdapter = mimic);
  }

  _Fixture._({required this.mimic, required Dio dio}) : _dio = dio;

  final WordPressMimic mimic;
  final Dio _dio;

  Future<Response<String>> getFeed({
    required SpeakLanguage language,
    MimicCredentials credentials = testWordPressCredentials,
  }) => _dio.get<String>(
    'https://wp.test/wp-json/wp/v2/speaks'
    '?excerpt[]=${language.excerpt.value}',
    options: Options(
      responseType: ResponseType.plain,
      headers: {'Authorization': credentials.header},
      validateStatus: (status) => true,
    ),
  );

  Future<Response<String>> getWithoutCredentials({required _Url url}) =>
      _dio.get<String>(
        url.value,
        options: Options(validateStatus: (status) => true),
      );
}
