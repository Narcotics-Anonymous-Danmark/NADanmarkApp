@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/moment_fixture.dart';

void main() {
  group('the legacy moment fixture', () {
    test('covers every anniversary kind', () {
      final fixture = _Fixture();

      expect(fixture.uncoveredKinds, isEmpty);
    });

    test('records upcoming anniversaries', () {
      final fixture = _Fixture();

      expect(fixture.recordedUpcoming, isNotEmpty);
    });
  });

  group('compared with the legacy moment code', () {
    test('breakdowns match', () {
      final fixture = _Fixture();

      expect(fixture.breakdownMismatches, isEmpty);
    });

    test("today's anniversary differs only by explained cases", () {
      final fixture = _Fixture();

      expect(fixture.unexplainedTodayMismatches, isEmpty);
    });

    test("today's anniversary differs on month-end echoes", () {
      final fixture = _Fixture();

      expect(fixture.todayMismatches, isNotEmpty);
    });

    test('upcoming anniversaries match', () {
      final fixture = _Fixture();

      expect(fixture.upcomingMismatches, isEmpty);
    });
  });
}

final class _Fixture {
  _Fixture() : _cases = momentCases();

  final List<MomentCase> _cases;

  Iterable<AnniversaryKind> get uncoveredKinds => AnniversaryKind.values.where(
    (kind) => !_cases.any(
      (entry) => entry.anniversaryToday.text.startsWith('${kind.keyTag.file}:'),
    ),
  );

  Iterable<String> get breakdownMismatches => _cases
      .where(
        (entry) =>
            CleanTime.between(cleanDate: entry.cleanDate, today: entry.today) !=
            entry.cleanTime,
      )
      .map((entry) => entry.label);

  Iterable<MomentCase> get todayMismatches => _cases.where(
    (entry) =>
        describeToday(
          today: AnniversaryToday.of(
            cleanDate: entry.cleanDate,
            today: entry.today,
          ),
        ) !=
        entry.anniversaryToday,
  );

  Iterable<String> get unexplainedTodayMismatches => todayMismatches
      .where(
        (entry) =>
            momentDifference(entry: entry) == MomentDifference.unexplained,
      )
      .map((entry) => entry.label);

  Iterable<MomentCase> get recordedUpcoming =>
      _cases.where((entry) => entry.upcoming is UpcomingRecorded);

  Iterable<String> get upcomingMismatches => recordedUpcoming
      .where(
        (entry) => switch (entry.upcoming) {
          UpcomingRecorded(:final entries) =>
            UpcomingAnniversary.within(
                      cleanDate: entry.cleanDate,
                      today: entry.today,
                    )
                    .map((upcoming) => describeUpcoming(upcoming: upcoming))
                    .join(',') !=
                entries.join(','),
          UpcomingNotRecorded() => false,
        },
      )
      .map((entry) => entry.label);
}
