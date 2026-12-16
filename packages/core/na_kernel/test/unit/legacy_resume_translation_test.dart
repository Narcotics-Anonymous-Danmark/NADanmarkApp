@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/media.dart';

void main() {
  group('resume points', () {
    test('resume points become entries', () {
      final fixture = _Fixture(dump: _bookAndSpeak);

      expect(fixture.translation.entries, [
        LegacyResumeEntry(
          kind: PlaylistKind.book,
          id: const PlaylistId('basic-text'),
          point: _bookPoint,
        ),
        LegacyResumeEntry(
          kind: PlaylistKind.speak,
          id: const PlaylistId(_speakUrl),
          point: _speakPoint,
        ),
      ]);
    });

    test('book points build the book index', () {
      final fixture = _Fixture(dump: _bookAndSpeak);

      expect(
        fixture.translation.indexOf(kind: PlaylistKind.book),
        ResumeIndex.empty.withPoint(
          id: const PlaylistId('basic-text'),
          point: _bookPoint,
        ),
      );
    });

    test('speak points build the speak index', () {
      final fixture = _Fixture(dump: _bookAndSpeak);

      expect(
        fixture.translation.indexOf(kind: PlaylistKind.speak),
        ResumeIndex.empty.withPoint(
          id: const PlaylistId(_speakUrl),
          point: _speakPoint,
        ),
      );
    });

    test('resume keys are counted as imported', () {
      final fixture = _Fixture(dump: _bookAndSpeak);

      expect(fixture.translation.importedKeys, const [
        StorageKey('mediaResume.book.basic-text'),
        StorageKey('mediaResume.speak.$_speakUrl'),
      ]);
      expect(fixture.translation.skippedKeys, isEmpty);
    });

    test('points stored as JSON text are read', () {
      final fixture = _Fixture(dump: _textPoint);

      expect(
        fixture.translation.entries.single.point.trackIndex,
        const TrackIndex(2),
      );
    });

    test('points without a time fall back to the import time', () {
      final fixture = _Fixture(dump: _textPoint);

      expect(fixture.translation.entries.single.point.updatedAt, _importTime);
    });
  });

  group('stale legacy index', () {
    test('is not trusted', () {
      final fixture = _Fixture(dump: _staleIndex);

      expect(fixture.translation.entries, isEmpty);
      expect(
        fixture.translation.indexOf(kind: PlaylistKind.book),
        ResumeIndex.empty,
      );
    });

    test('is neither imported nor skipped', () {
      final fixture = _Fixture(dump: _staleIndex);

      expect(fixture.translation.importedKeys, isEmpty);
      expect(fixture.translation.skippedKeys, isEmpty);
    });
  });

  group('malformed points', () {
    test('give no entries', () {
      final fixture = _Fixture(dump: _malformed);

      expect(fixture.translation.entries, isEmpty);
    });

    test('are skipped', () {
      final fixture = _Fixture(dump: _malformed);

      expect(fixture.translation.skippedKeys, const [
        StorageKey('mediaResume.book.how-and-why'),
        StorageKey('mediaResume.book.'),
        StorageKey('mediaResume.speak.$_speakUrl'),
      ]);
    });
  });

  group('a dump without resume keys', () {
    test('translates like an empty dump', () {
      final fixture = _Fixture(dump: const {'language': 'en'});

      expect(fixture.translation, _Fixture(dump: const {}).translation);
    });

    test('translates to no entries', () {
      final fixture = _Fixture(dump: const {'language': 'en'});

      expect(fixture.translation.entries, isEmpty);
    });

    test('describes itself', () {
      final fixture = _Fixture(dump: const {'language': 'en'});

      expect(
        fixture.translation.toString(),
        contains('LegacyResumeTranslation'),
      );
    });

    test('hashes like an empty dump', () {
      final fixture = _Fixture(dump: const {'language': 'en'});

      expect(
        fixture.translation.hashCode,
        _Fixture(dump: const {}).translation.hashCode,
      );
    });
  });

  group('the dump', () {
    test('keeps the resume entries in its JSON', () {
      final dump = LegacyStoreDumpDto.fromJson(_bookOnly);

      expect(dump.toJson()['mediaResume'], _bookOnly);
    });

    test('compares by value', () {
      expect(
        LegacyStoreDumpDto.fromJson(_bookOnly),
        LegacyStoreDumpDto.fromJson(_bookOnly),
      );
    });
  });
}

const String _speakUrl = 'https://x.dk/a.mp3';

final Instant _importTime = Instant(DateTime.utc(2026, 11, 4, 9));

const WireObject _basicTextPoint = {
  'trackId': 'u4',
  'trackIndex': 4,
  'position': 120,
  'duration': 600,
  'updatedAt': '2026-05-01T10:00:00.000Z',
};

const WireObject _speakWirePoint = {
  'trackId': _speakUrl,
  'trackIndex': 0,
  'position': 250,
  'updatedAt': '2026-05-02T10:00:00.000Z',
};

const WireObject _bookAndSpeak = {
  'mediaResume.book.basic-text': _basicTextPoint,
  'mediaResume.speak.$_speakUrl': _speakWirePoint,
  'language': 'da',
};

const WireObject _bookOnly = {'mediaResume.book.basic-text': _basicTextPoint};

const WireObject _staleIndex = {
  'mediaResume.index.book': {'how-and-why': _basicTextPoint},
};

const WireObject _malformed = {
  'mediaResume.book.how-and-why': {'trackIndex': 'two', 'position': 5},
  'mediaResume.book.': _basicTextPoint,
  'mediaResume.speak.$_speakUrl': 'not json',
};

const WireObject _textPoint = {
  'mediaResume.book.how-and-why':
      '{"trackId":"u2","trackIndex":2,"position":30}',
};

final ResumePoint _bookPoint = aPoint(
  trackId: const TrackId('u4'),
  updatedAt: Instant(DateTime.utc(2026, 5, 1, 10)),
);

final ResumePoint _speakPoint = aPoint(
  trackId: const TrackId(_speakUrl),
  trackIndex: const TrackIndex(0),
  position: 250.seconds,
  length: const UnknownLength(),
  updatedAt: Instant(DateTime.utc(2026, 5, 2, 10)),
);

final class _Fixture {
  _Fixture({required WireObject dump})
    : translation = _translator.translate(
        dump: LegacyStoreDumpDto.fromJson(dump),
        importedAt: _importTime,
      );

  static const LegacyResumeTranslator _translator = LegacyResumeTranslator();

  final LegacyResumeTranslation translation;
}
