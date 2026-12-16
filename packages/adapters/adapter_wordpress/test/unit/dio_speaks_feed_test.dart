@Tags(['unit'])
library;

import 'package:adapter_wordpress/adapter_wordpress.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('Requirement: Feed', () {
    group('languages', () {
      test('the Danish feed maps Danish groups', () async {
        final fixture = _Fixture();

        final danish = await fixture.groups(language: SpeakLanguage.danish);

        expect(danish.first.title, const FeedText('KOKNA - København'));
        expect(
          danish.every((group) => group.language == SpeakLanguage.danish),
          isTrue,
        );
      });

      test('the English feed maps English groups', () async {
        final fixture = _Fixture();

        final english = await fixture.groups(language: SpeakLanguage.english);

        expect(english.first.language, SpeakLanguage.english);
      });

      test('each language asks for its excerpt with Basic auth', () async {
        final fixture = _Fixture();

        await fixture.groups(language: SpeakLanguage.danish);
        await fixture.groups(language: SpeakLanguage.english);

        expect(fixture.requests.map((request) => request.uri.path), [
          '/wp-json/wp/v2/speaks',
          '/wp-json/wp/v2/speaks',
        ]);
        expect(
          fixture.requests.map(
            (request) => request.uri.queryParameters['excerpt[]'],
          ),
          ['NA-SPEAKS-DK', 'NA-SPEAKS-EN'],
        );
        expect(
          fixture.requests.map((request) => request.authorisation),
          everyElement(Authorisation.accepted),
        );
      });
    });

    group('endpoints', () {
      test('the URL keeps excerpt[] literally', () {
        expect(
          _endpoints.speaks(language: SpeakLanguage.english),
          'https://wp.test/wp-json/wp/v2/speaks?excerpt[]=NA-SPEAKS-EN',
        );
      });

      test('a base without a trailing slash keeps excerpt[] literally', () {
        const endpoints = WordPressEndpoints(
          base: WordPressBaseUrl('https://wp.test'),
          credentials: NoCredentials(),
        );

        expect(
          endpoints.speaks(language: SpeakLanguage.danish),
          'https://wp.test/wp-json/wp/v2/speaks?excerpt[]=NA-SPEAKS-DK',
        );
      });
    });

    group('credentials', () {
      test('empty credentials send no Authorization header', () async {
        final fixture = _Fixture(
          endpoints: WordPressEndpoints(
            base: const WordPressBaseUrl('https://wp.test'),
            credentials: WordPressCredentials.of(
              credentials: const BasicCredentials(' '),
            ),
          ),
        );

        final outcome = await fixture.load(language: SpeakLanguage.danish);

        expect(outcome, isA<Err<List<FeedGroup>, Failure>>());
        expect(fixture.requests.single.authorisation, Authorisation.missing);
      });

      test('user and password become Basic auth', () {
        expect(
          WordPressCredentials.of(credentials: const BasicCredentials('a:b')),
          isA<BasicAuth>(),
        );
      });
    });

    group('failures', () {
      test('server errors are network failures', () async {
        final fixture = _Fixture.replying(
          danish: const WordPressError(status: HttpStatus(500)),
        );

        final outcome = await fixture.load(language: SpeakLanguage.danish);

        expect(
          outcome,
          _Fixture.failedWith(
            failure: isA<NetworkFailure>().having(
              (failure) => failure.detail,
              'detail',
              endsWith('badResponse 500'),
            ),
          ),
        );
      });

      test('unreachable servers are network failures', () async {
        final fixture = _Fixture.replying(
          english: const WordPressUnreachable(),
        );

        final outcome = await fixture.load(language: SpeakLanguage.english);

        expect(outcome, _Fixture.failedWith(failure: isA<NetworkFailure>()));
      });

      test('malformed bodies are decode failures', () async {
        final fixture = _Fixture.replying(danish: const WordPressMalformed());

        final outcome = await fixture.load(language: SpeakLanguage.danish);

        expect(outcome, _Fixture.failedWith(failure: isA<DecodeFailure>()));
      });

      test('an empty object is an empty feed', () async {
        final fixture = _Fixture.replyingToBoth(
          reply: const WordPressEmptyObject(),
        );

        final english = await fixture.groups(language: SpeakLanguage.english);

        expect(english, isEmpty);
      });
    });

    group('wordpressOverrides', () {
      test('the overrides bind the port', () {
        final container = ProviderContainer(
          overrides: wordpressOverrides(dio: Dio(), endpoints: _endpoints),
        );
        addTearDown(container.dispose);

        expect(container.read(speaksFeedPortProvider), isA<DioSpeaksFeed>());
      });
    });
  });
}

const WordPressEndpoints _endpoints = WordPressEndpoints(
  base: WordPressBaseUrl('https://wp.test/'),
  credentials: BasicAuth(credentials: BasicCredentials('test:test')),
);

final class _Fixture {
  factory _Fixture({WordPressEndpoints endpoints = _endpoints}) {
    final mimic = WordPressMimic();
    return _Fixture._(
      mimic: mimic,
      feed: DioSpeaksFeed(
        dio: Dio()..httpClientAdapter = mimic,
        endpoints: endpoints,
      ),
    );
  }

  factory _Fixture.replying({
    WordPressReply danish = const WordPressEmptyObject(),
    WordPressReply english = const WordPressEmptyObject(),
  }) {
    final fixture = _Fixture();
    fixture._mimic
      ..serve(language: SpeakLanguage.danish, reply: danish)
      ..serve(language: SpeakLanguage.english, reply: english);
    return fixture;
  }

  factory _Fixture.replyingToBoth({required WordPressReply reply}) {
    final fixture = _Fixture();
    fixture._mimic.serveBoth(reply: reply);
    return fixture;
  }

  const _Fixture._({
    required WordPressMimic mimic,
    required DioSpeaksFeed feed,
  }) : _mimic = mimic,
       _feed = feed;

  final WordPressMimic _mimic;
  final DioSpeaksFeed _feed;

  static Matcher failedWith({required Matcher failure}) =>
      isA<Err<List<FeedGroup>, Failure>>().having(
        (err) => err.error,
        'error',
        failure,
      );

  List<WordPressRequest> get requests => _mimic.requests;

  Future<Outcome<List<FeedGroup>, Failure>> load({
    required SpeakLanguage language,
  }) => _feed.feed(language: language);

  Future<List<FeedGroup>> groups({required SpeakLanguage language}) async =>
      switch (await load(language: language)) {
        Ok(:final value) => value,
        Err(:final error) => throw StateError('$error'),
      };
}
