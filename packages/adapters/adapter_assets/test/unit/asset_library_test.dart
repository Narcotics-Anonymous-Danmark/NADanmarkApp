@Tags(['unit'])
library;

import 'package:adapter_assets/adapter_assets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';
import 'package:riverpod/riverpod.dart';

void main() {
  group('AssetAudiobooks', () {
    test('chapter counts', () async {
      final fixture = _Fixture.repo();

      final counts = [
        for (final id in AudiobookId.values)
          _valueOf(await fixture.audiobooks.load(book: id)).chapters.length,
      ];

      expect(counts, [97, 39, 13]);
    });

    test('totals match the chapters', () async {
      final fixture = _Fixture.repo();

      for (final id in AudiobookId.values) {
        final book = _valueOf(await fixture.audiobooks.load(book: id));

        expect(_totalOf(book), id.total.length.orZero, reason: id.name);
      }
    });

    group('chapters', () {
      test('keep the book title', () async {
        final fixture = _Fixture.repo();

        final book = await fixture.basicText();

        expect(book.title, const PlaylistTitle('Basis Tekst'));
      });

      test('keep their titles and labels', () async {
        final fixture = _Fixture.repo();

        final book = await fixture.basicText();

        expect(
          book.chapters.first.title,
          const TrackTitle('01. Vores Symbol + Forord Til Sjette Udgave'),
        );
        expect(book.chapters.first.label, const DurationLabel('8:10'));
      });

      test('keep their https URLs on the club host', () async {
        final fixture = _Fixture.repo();

        final book = await fixture.basicText();

        expect(
          book.chapters.every(
            (chapter) =>
                chapter.url.uri.isScheme('https') &&
                chapter.url.uri.host == 'www.nadanmark.dk',
          ),
          isTrue,
        );
      });

      test('become a playlist with the first URL as track id', () async {
        final fixture = _Fixture.repo();
        final book = await fixture.basicText();

        final playlist = book.playlist(cover: const NoCover());

        expect(playlist.id, const PlaylistId('basic-text'));
        expect(playlist.kind, PlaylistKind.book);
        expect(
          playlist.tracks.first.id.value,
          book.chapters.first.url.uri.toString(),
        );
      });
    });

    test('a missing asset is unavailable', () async {
      final fixture = _Fixture.empty();

      final outcome = await fixture.audiobooks.load(
        book: AudiobookId.howAndWhy,
      );

      expect(
        outcome,
        isA<Err<Audiobook, Failure>>().having(
          (err) => err.error,
          'error',
          isA<UnavailableFailure>(),
        ),
      );
    });

    test('malformed books are decode failures', () {
      for (final text in _malformedBooks) {
        expect(
          AssetAudiobooks.decode(book: AudiobookId.basicText, text: text),
          isA<Err<Audiobook, Failure>>(),
          reason: text,
        );
      }
    });

    test('a chapter without a duration has an unknown length', () {
      final book = _valueOf(
        AssetAudiobooks.decode(
          book: AudiobookId.basicText,
          text: _chapterWithoutDuration,
        ),
      );

      expect(book.chapters.single.label.length, const UnknownLength());
    });
  });

  group('AssetReadings', () {
    test('seven readings with their titles', () async {
      final fixture = _Fixture.repo();

      final readings = await fixture.readingCollection();

      expect(readings.readings.map((reading) => reading.title.text), [
        'Hvem er en addict?',
        "Hvad er NA's program?",
        'Hvorfor er vi her?',
        'Sådan virker det',
        "NA's Tolv Traditioner",
        'Vi kommer i bedring',
        'Bare for i dag',
      ]);
    });

    test('readings keep their colours', () async {
      final fixture = _Fixture.repo();

      final readings = await fixture.readingCollection();

      expect(readings.readings.map((reading) => reading.colour.argb), [
        0xFF9AD9E8,
        0xFFF8E937,
        0xFFF0E4AF,
        0xFFFFFFFF,
        0xFFE0DAD8,
        0xFF55CC80,
        0xFFD7B7D6,
      ]);
    });

    test('a reading keeps its own heading', () async {
      final fixture = _Fixture.repo();

      final readings = await fixture.readingCollection();

      expect(
        readings.readings[1].heading,
        const ReadingHeading('Hvad er Narcotics Anonymous’ program?'),
      );
    });

    group('steps and traditions', () {
      test('are numbered', () async {
        final fixture = _Fixture.repo();

        final readings = await fixture.readingCollection();

        expect(_numbered(readings.readings[3]), hasLength(12));
        expect(_numbered(readings.readings[4]), hasLength(12));
      });

      test('step 3 is emphasised', () async {
        final fixture = _Fixture.repo();
        final readings = await fixture.readingCollection();

        final step = _numbered(readings.readings[3])[2];

        expect(
          step.spans
              .where((span) => span.emphasis == Emphasis.emphasised)
              .single
              .text,
          const ReadingText('som vi opfattede Ham'),
        );
        expect(
          step.plainText,
          endsWith('omsorgen fra Gud, som vi opfattede Ham.'),
        );
      });

      test('just for today has five hanging paragraphs', () async {
        final fixture = _Fixture.repo();

        final readings = await fixture.readingCollection();

        expect(
          readings.readings[6].blocks.whereType<HangingParagraph>(),
          hasLength(5),
        );
      });
    });

    test('a missing asset is unavailable', () async {
      final fixture = _Fixture.empty();

      final outcome = await fixture.readings.load();

      expect(
        outcome,
        isA<Err<ReadingCollection, Failure>>().having(
          (err) => err.error,
          'error',
          isA<UnavailableFailure>(),
        ),
      );
    });

    test('malformed readings are decode failures', () {
      for (final text in _malformedReadings) {
        expect(
          AssetReadings.decode(text: text),
          isA<Err<ReadingCollection, Failure>>(),
          reason: text,
        );
      }
    });
  });

  test('the overrides bind both ports', () {
    final fixture = _Fixture.repo();

    final container = fixture.overriddenContainer();

    expect(container.read(audiobooksPortProvider), isA<AssetAudiobooks>());
    expect(container.read(readingsPortProvider), isA<AssetReadings>());
  });
}

const _chapterWithoutDuration =
    '{"bookTitle":"X","chapters":'
    '[{"title":"a","url":"https://x.dk/a.mp3"}]}';

const _malformedBooks = [
  'not json',
  '[]',
  '{"bookTitle":"X","chapters":[]}',
  '{"chapters":[{"title":"a","url":"https://x.dk/a.mp3"}]}',
  '{"bookTitle":"X","chapters":[{"title":"a","url":"not a url"}]}',
  '{"bookTitle":"X","chapters":[{"title":"","url":"https://x.dk/a.mp3"}]}',
  '{"bookTitle":"X","chapters":"oops"}',
];

const _block = '{"kind":"paragraph","spans":[{"text":"a"}]}';
const _white = '"title":"a","heading":"a","background":"#FFFFFF"';
const _flagged = '{"kind":"paragraph","spans":[{"text":"a","emphasis":"yes"}]}';

const _malformedReadings = [
  'not json',
  '[]',
  '[{"title":"a","heading":"a","background":"red","blocks":[$_block]}]',
  '[{"title":"a","heading":"a","background":"#FFFFFF","blocks":[]}]',
  '[{"title":"","heading":"a","background":"#FFFFFF","blocks":[$_block]}]',
  '[{$_white,"blocks":[{"kind":"poem"}]}]',
  '[{$_white,"blocks":[{"kind":"numbered","items":[]}]}]',
  '[{$_white,"blocks":[{"kind":"hanging","spans":[]}]}]',
  '[{$_white,"blocks":[$_flagged]}]',
];

Duration _totalOf(Audiobook book) => book.chapterLengths.fold(
  Duration.zero,
  (sum, length) => sum + length.orZero,
);

T _valueOf<T>(Outcome<T, Failure> outcome) => switch (outcome) {
  Ok(:final value) => value,
  Err(:final error) => throw StateError('$error'),
};

List<ReadingLine> _numbered(Reading reading) =>
    reading.blocks.whereType<NumberedList>().single.items;

final class _Fixture {
  _Fixture._({required this.bundle})
    : audiobooks = AssetAudiobooks(bundle: bundle),
      readings = AssetReadings(bundle: bundle);

  factory _Fixture.repo() => _Fixture._(bundle: RepoAssetBundle.locate());

  factory _Fixture.empty() => _Fixture._(bundle: EmptyAssetBundleMimic());

  final AssetBundle bundle;
  final AssetAudiobooks audiobooks;
  final AssetReadings readings;

  Future<Audiobook> basicText() async =>
      _valueOf(await audiobooks.load(book: AudiobookId.basicText));

  Future<ReadingCollection> readingCollection() async =>
      _valueOf(await readings.load());

  ProviderContainer overriddenContainer() {
    final container = ProviderContainer(
      overrides: assetsOverrides(bundle: bundle),
    );
    addTearDown(container.dispose);
    return container;
  }
}
