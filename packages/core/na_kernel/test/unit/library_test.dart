@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('book ids', () {
    test('carry the playlist id', () {
      expect(AudiobookId.values.map((book) => book.playlistId.value), [
        'basic-text',
        'how-and-why',
        'step-working-guides',
      ]);
    });

    test('carry the legacy totals', () {
      expect(AudiobookId.values.map((book) => book.total.text), [
        '13:53:58',
        '06:11:37',
        '05:03:49',
      ]);
    });
  });

  group('a book playlist', () {
    test('is a book', () {
      final playlist = _book().playlist(cover: const NoCover());

      expect(playlist.kind, PlaylistKind.book);
    });

    test('carries the book id and title', () {
      final playlist = _book().playlist(cover: const NoCover());

      expect(playlist.id, const PlaylistId('how-and-why'));
      expect(playlist.title, const PlaylistTitle('Det Virker'));
    });

    test('has tracks by URL', () {
      final playlist = _book().playlist(cover: const NoCover());

      expect(
        playlist.tracks.single,
        MediaTrack(
          id: const TrackId('https://www.nadanmark.dk/1.mp3'),
          title: const TrackTitle('01. Indledning'),
          url: AudioUrl(Uri.parse('https://www.nadanmark.dk/1.mp3')),
          label: const DurationLabel('3:45'),
        ),
      );
    });

    test('chapter lengths come from the labels', () {
      expect(_book().chapterLengths, [
        const KnownLength(duration: Duration(seconds: 225)),
      ]);
    });
  });

  group('books and chapters', () {
    test('books compare by value', () {
      expect(_book(), _book());
      expect(_book().hashCode, _book().hashCode);
    });

    test('books with other chapters differ', () {
      expect(
        _book(),
        isNot(
          _bookWith(chapters: [_chapter(title: const TrackTitle('x'))]),
        ),
      );
    });

    test('chapters compare by value', () {
      expect(_chapter(), _chapter());
      expect(_chapter().hashCode, _chapter().hashCode);
    });

    test('chapters describe their title', () {
      expect(_chapter().toString(), 'Chapter(01. Indledning)');
    });

    test('books describe their id and chapter count', () {
      expect(_book().toString(), 'Audiobook(how-and-why, 1 chapters)');
    });
  });

  group('readings', () {
    test('lines join their spans', () {
      expect(_line.plainText, 'Gud, som vi opfattede Ham');
    });

    test('spans compare by value', () {
      expect(
        _line.spans.first,
        const ReadingSpan(text: ReadingText('Gud, '), emphasis: Emphasis.plain),
      );
      expect(_line.spans.first.hashCode, _line.spans.first.hashCode);
    });

    test('a collection picks the reading at the index', () {
      expect(_collection.at(index: const ReadingIndex(1)).title.text, 'B');
    });

    test('a collection clamps an index past the end', () {
      expect(_collection.at(index: const ReadingIndex(9)).title.text, 'B');
    });

    test('a collection clamps a negative index', () {
      expect(_collection.at(index: const ReadingIndex(-1)).title.text, 'A');
    });

    test('readings describe their title', () {
      expect(_first.toString(), 'Reading(A)');
    });
  });
}

const ReadingLine _line = ReadingLine(
  spans: [
    ReadingSpan(text: ReadingText('Gud, '), emphasis: Emphasis.plain),
    ReadingSpan(
      text: ReadingText('som vi opfattede Ham'),
      emphasis: Emphasis.emphasised,
    ),
  ],
);

const Reading _first = Reading(
  title: ReadingTitle('A'),
  heading: ReadingHeading('A'),
  colour: ReadingColour(0xFFFFFFFF),
  blocks: [ReadingParagraph(line: _line)],
);

const ReadingCollection _collection = ReadingCollection(
  readings: [
    _first,
    Reading(
      title: ReadingTitle('B'),
      heading: ReadingHeading('B'),
      colour: ReadingColour(0xFF000000),
      blocks: [
        HangingParagraph(line: _line),
        NumberedList(items: [_line]),
      ],
    ),
  ],
);

Chapter _chapter({TrackTitle title = const TrackTitle('01. Indledning')}) =>
    Chapter(
      title: title,
      url: AudioUrl(Uri.parse('https://www.nadanmark.dk/1.mp3')),
      label: const DurationLabel('3:45'),
    );

Audiobook _book() => _bookWith(chapters: [_chapter()]);

Audiobook _bookWith({required List<Chapter> chapters}) => Audiobook(
  id: AudiobookId.howAndWhy,
  title: const PlaylistTitle('Det Virker'),
  chapters: chapters,
);
