@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/media.dart';

void main() {
  group('KnownLength', () {
    test('equals a length of the same duration', () {
      expect(lengthOf(5.seconds), lengthOf(5.seconds));
      expect(lengthOf(5.seconds).hashCode, lengthOf(5.seconds).hashCode);
    });

    test('is not an unknown length', () {
      expect(lengthOf(5.seconds), isNot(const UnknownLength()));
    });

    test('describes its duration in seconds', () {
      expect(lengthOf(5.seconds).toString(), contains('5 s'));
    });
  });

  group('UnknownLength', () {
    test('equals any other unknown length', () {
      expect(const UnknownLength(), const UnknownLength());
      expect(const UnknownLength().hashCode, const UnknownLength().hashCode);
    });

    test('describes itself', () {
      expect(const UnknownLength().toString(), 'UnknownLength');
    });
  });

  group('BundledCover', () {
    test('equals a cover of the same asset', () {
      expect(_cover, const BundledCover(asset: AssetKey('covers/a.png')));
      expect(
        _cover.hashCode,
        const BundledCover(asset: AssetKey('covers/a.png')).hashCode,
      );
    });

    test('describes its asset', () {
      expect(_cover.toString(), contains('covers/a.png'));
    });
  });

  group('NoCover', () {
    test('equals any other missing cover', () {
      expect(const NoCover(), const NoCover());
      expect(const NoCover().hashCode, const NoCover().hashCode);
    });

    test('describes itself', () {
      expect(const NoCover().toString(), 'NoCover');
    });
  });

  group('MediaTrack', () {
    test('equals a track with the same fields', () {
      expect(aTrack(), aTrack());
      expect(aTrack().hashCode, aTrack().hashCode);
    });

    test('describes its title', () {
      expect(aTrack().toString(), contains('01. Track'));
    });
  });

  group('PlayerIdle', () {
    test('equals any other idle player', () {
      expect(const PlayerIdle(), const PlayerIdle());
      expect(const PlayerIdle().hashCode, const PlayerIdle().hashCode);
    });

    test('describes itself', () {
      expect(const PlayerIdle().toString(), 'PlayerIdle');
    });
  });

  group('ResumePoint', () {
    test('equals a point with the same fields', () {
      expect(aPoint(), aPoint());
      expect(aPoint().hashCode, aPoint().hashCode);
    });

    test('describes its track and position', () {
      expect(aPoint().toString(), contains('ResumePoint(4 @ 120 s'));
    });
  });

  group('NotStarted', () {
    test('equals any other unstarted resume state', () {
      expect(const NotStarted(), const NotStarted());
      expect(const NotStarted().hashCode, const NotStarted().hashCode);
    });

    test('describes itself', () {
      expect(const NotStarted().toString(), 'NotStarted');
    });
  });

  group('ResumeAt', () {
    test('equals a resume state at the same point', () {
      expect(ResumeAt(point: aPoint()), ResumeAt(point: aPoint()));
      expect(
        ResumeAt(point: aPoint()).hashCode,
        ResumeAt(point: aPoint()).hashCode,
      );
    });

    test('describes itself', () {
      expect(ResumeAt(point: aPoint()).toString(), contains('ResumeAt'));
    });
  });

  group('TrackStart', () {
    test('equals a start at the same track and position', () {
      expect(_trackStart(), _trackStart());
      expect(_trackStart().hashCode, _trackStart().hashCode);
    });

    test('describes its track and position', () {
      expect(_trackStart().toString(), 'TrackStart(2 @ 3 s)');
    });
  });

  group('KnownFraction', () {
    test('equals a fraction of the same value', () {
      expect(_half, const KnownFraction(value: 0.5));
      expect(_half.hashCode, const KnownFraction(value: 0.5).hashCode);
    });

    test('describes its value', () {
      expect(_half.toString(), 'KnownFraction(0.5)');
    });
  });

  group('UnknownFraction', () {
    test('equals any other unknown fraction', () {
      expect(const UnknownFraction(), const UnknownFraction());
      expect(
        const UnknownFraction().hashCode,
        const UnknownFraction().hashCode,
      );
    });

    test('counts as zero', () {
      expect(const UnknownFraction().orZero, 0);
    });

    test('describes itself', () {
      expect(const UnknownFraction().toString(), 'UnknownFraction');
    });
  });

  group('NoProgress', () {
    test('equals any other missing progress', () {
      expect(const NoProgress(), const NoProgress());
      expect(const NoProgress().hashCode, const NoProgress().hashCode);
    });

    test('describes itself', () {
      expect(const NoProgress().toString(), 'NoProgress');
    });
  });

  group('ResumeProgress', () {
    test('equals progress with the same fields', () {
      expect(_resumeProgress(), _resumeProgress());
      expect(_resumeProgress().hashCode, _resumeProgress().hashCode);
    });

    test('describes its position', () {
      expect(_resumeProgress().toString(), contains('ResumeProgress(5 s'));
    });
  });

  group('LiveProgress', () {
    test('equals progress with the same fields', () {
      expect(_liveProgress(), _liveProgress());
      expect(_liveProgress().hashCode, _liveProgress().hashCode);
    });

    test('describes its position', () {
      expect(_liveProgress().toString(), contains('LiveProgress(5 s'));
    });
  });

  group('NoBookProgress', () {
    test('equals any other missing book progress', () {
      expect(const NoBookProgress(), const NoBookProgress());
      expect(const NoBookProgress().hashCode, const NoBookProgress().hashCode);
    });

    test('describes itself', () {
      expect(const NoBookProgress().toString(), 'NoBookProgress');
    });
  });

  group('SavedBookProgress', () {
    test('equals progress with the same fields', () {
      expect(_savedBook, _savedBookCopy);
      expect(_savedBook.hashCode, _savedBookCopy.hashCode);
    });

    test('describes its chapter of the count', () {
      expect(_savedBook.toString(), contains('SavedBookProgress(1/3'));
    });
  });

  group('LiveBookProgress', () {
    test('equals progress with the same fields', () {
      expect(_liveBook, _liveBookCopy);
      expect(_liveBook.hashCode, _liveBookCopy.hashCode);
    });

    test('describes its chapter of the count', () {
      expect(_liveBook.toString(), contains('LiveBookProgress(1/3'));
    });
  });

  group('ResumeIndex', () {
    test('equals an index with the same points', () {
      expect(_resumeIndex(), _resumeIndex());
      expect(_resumeIndex().hashCode, _resumeIndex().hashCode);
    });

    test('describes itself', () {
      expect(_resumeIndex().toString(), contains('ResumeIndex'));
    });
  });

  group('LegacyResumeEntry', () {
    test('equals an entry with the same fields', () {
      expect(_legacyEntry(), _legacyEntry());
      expect(_legacyEntry().hashCode, _legacyEntry().hashCode);
    });

    test('describes its legacy storage key', () {
      expect(
        _legacyEntry().toString(),
        contains('mediaResume.book.basic-text'),
      );
    });
  });

  group('TrackIndex', () {
    test('knows its neighbours', () {
      expect(const TrackIndex(2).next, const TrackIndex(3));
      expect(const TrackIndex(2).previous, const TrackIndex(1));
    });

    test('knows its ordinal', () {
      expect(const TrackIndex(2).ordinal, const ChapterCount(3));
    });
  });

  group('ResumePointDto', () {
    test('equals a DTO with the same fields', () {
      expect(
        _dto,
        const ResumePointDto(trackId: 'a', trackIndex: 1, position: 2),
      );
      expect(
        _dto.hashCode,
        const ResumePointDto(trackId: 'a', trackIndex: 1, position: 2).hashCode,
      );
    });

    test('differs by track', () {
      expect(_dto, isNot(const ResumePointDto(trackId: 'b')));
    });
  });
}

const BundledCover _cover = BundledCover(asset: AssetKey('covers/a.png'));

const KnownFraction _half = KnownFraction(value: 0.5);

const SavedBookProgress _savedBook = SavedBookProgress(
  chapter: TrackIndex(1),
  count: ChapterCount(3),
  fraction: UnknownFraction(),
  remaining: UnknownLength(),
);

const SavedBookProgress _savedBookCopy = SavedBookProgress(
  chapter: TrackIndex(1),
  count: ChapterCount(3),
  fraction: UnknownFraction(),
  remaining: UnknownLength(),
);

const LiveBookProgress _liveBook = LiveBookProgress(
  chapter: TrackIndex(1),
  count: ChapterCount(3),
  fraction: UnknownFraction(),
);

const LiveBookProgress _liveBookCopy = LiveBookProgress(
  chapter: TrackIndex(1),
  count: ChapterCount(3),
  fraction: UnknownFraction(),
);

const ResumePointDto _dto = ResumePointDto(
  trackId: 'a',
  trackIndex: 1,
  position: 2,
);

TrackStart _trackStart() =>
    TrackStart(index: const TrackIndex(2), position: 3.seconds);

ResumeProgress _resumeProgress() => ResumeProgress(
  position: 5.seconds,
  fraction: const UnknownFraction(),
  remaining: const UnknownLength(),
);

LiveProgress _liveProgress() => LiveProgress(
  position: 5.seconds,
  length: const UnknownLength(),
  fraction: const UnknownFraction(),
);

ResumeIndex _resumeIndex() => ResumeIndex.empty.withPoint(
  id: const PlaylistId('a'),
  point: aPoint(),
);

LegacyResumeEntry _legacyEntry() => LegacyResumeEntry(
  kind: PlaylistKind.book,
  id: const PlaylistId('basic-text'),
  point: aPoint(),
);
