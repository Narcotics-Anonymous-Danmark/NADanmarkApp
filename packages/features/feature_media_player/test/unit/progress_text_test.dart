@Tags(['unit'])
library;

import 'package:feature_media_player/feature_media_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_l10n/na_l10n.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('resume labels', () {
    test('continue label', () {
      final fixture = _Fixture();

      final progress = fixture.track(
        progress: TrackProgress.ofResume(
          resume: ResumeAt(
            point: aResumePoint(
              position: 65.seconds,
              length: KnownLength(duration: 600.seconds),
            ),
          ),
          label: const UnknownLength(),
        ),
      );

      expect(fixture.labelOf(progress: progress), _continueLabel);
      expect(
        progress,
        const VisibleProgress(
          fraction: NaFraction(65 / 600),
          label: NaLabel(_continueLabel),
        ),
      );
    });

    test('resume label in Danish', () {
      final fixture = _Fixture(locale: const Locale('da'));

      final progress = fixture.track(
        progress: TrackProgress.ofResume(
          resume: ResumeAt(
            point: aResumePoint(
              position: 95.seconds,
              length: const UnknownLength(),
            ),
          ),
          label: KnownLength(duration: 490.seconds),
        ),
      );

      expect(
        fixture.labelOf(progress: progress),
        'Fortsæt fra 1:35 · 6:35 tilbage',
      );
    });
  });

  group('live labels', () {
    test('with a length', () {
      final fixture = _Fixture();

      final progress = fixture.track(
        progress: TrackProgress.live(
          position: 30.seconds,
          length: KnownLength(duration: 490.seconds),
        ),
      );

      expect(fixture.labelOf(progress: progress), 'Now playing · 0:30 / 8:10');
    });

    test('without a length', () {
      final fixture = _Fixture();

      final progress = fixture.track(
        progress: TrackProgress.live(
          position: 30.seconds,
          length: const UnknownLength(),
        ),
      );

      expect(fixture.labelOf(progress: progress), 'Now playing · 0:30');
    });

    test('no progress is hidden', () {
      final fixture = _Fixture();

      final progress = fixture.track(progress: const NoProgress());

      expect(progress, const HiddenProgress());
    });
  });

  group('book labels', () {
    test('saved book progress', () {
      final fixture = _Fixture();

      final progress = fixture.book(
        progress: SavedBookProgress(
          chapter: const TrackIndex(4),
          count: const ChapterCount(97),
          fraction: const KnownFraction(value: 0.1),
          remaining: KnownLength(duration: 3600.seconds),
        ),
      );

      expect(
        fixture.labelOf(progress: progress),
        'Chapter 5 of 97 · 1:00:00 left',
      );
    });

    test('live book progress', () {
      final fixture = _Fixture();

      final progress = fixture.book(
        progress: const LiveBookProgress(
          chapter: TrackIndex(2),
          count: ChapterCount(39),
          fraction: UnknownFraction(),
        ),
      );

      expect(
        fixture.labelOf(progress: progress),
        'Now playing · Chapter 3 of 39',
      );
    });

    test('no book progress is hidden', () {
      final fixture = _Fixture();

      final progress = fixture.book(progress: const NoBookProgress());

      expect(progress, const HiddenProgress());
    });
  });

  group('HiddenProgress', () {
    test('prints its name', () {
      expect(const HiddenProgress().toString(), 'HiddenProgress');
    });

    test('compares by value', () {
      expect(const HiddenProgress().hashCode, const HiddenProgress().hashCode);
    });
  });
}

const String _continueLabel = 'Continue from 1:05 · 8:55 left';

final class _Fixture {
  _Fixture({Locale locale = const Locale('en')})
    : _texts = ProgressTexts(l10n: lookupAppLocalizations(locale));

  final ProgressTexts _texts;

  ShownProgress track({required TrackProgress progress}) =>
      _texts.track(progress: progress);

  ShownProgress book({required BookProgress progress}) =>
      _texts.book(progress: progress);

  String labelOf({required ShownProgress progress}) => switch (progress) {
    VisibleProgress(:final label) => label.value,
    HiddenProgress() => '',
  };
}
