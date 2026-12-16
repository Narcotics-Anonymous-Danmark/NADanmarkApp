@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/dates.dart';

void main() {
  group('Failure value semantics', () {
    group('NetworkFailure', () {
      test('equals a copy of itself', () {
        expect(
          const NetworkFailure(detail: 'offline'),
          const NetworkFailure(detail: 'offline'),
        );
      });

      test('hashes like a copy of itself', () {
        expect(
          const NetworkFailure(detail: 'offline').hashCode,
          const NetworkFailure(detail: 'offline').hashCode,
        );
      });

      test('describes itself as a failure', () {
        expect(
          const NetworkFailure(detail: 'offline').toString(),
          contains('Failure'),
        );
      });
    });

    group('DecodeFailure', () {
      test('equals a copy of itself', () {
        expect(
          const DecodeFailure(detail: 'bad json'),
          const DecodeFailure(detail: 'bad json'),
        );
      });

      test('hashes like a copy of itself', () {
        expect(
          const DecodeFailure(detail: 'bad json').hashCode,
          const DecodeFailure(detail: 'bad json').hashCode,
        );
      });

      test('describes itself as a failure', () {
        expect(
          const DecodeFailure(detail: 'bad json').toString(),
          contains('Failure'),
        );
      });
    });

    group('PermissionDeniedFailure', () {
      test('equals a copy of itself', () {
        expect(
          const PermissionDeniedFailure(),
          const PermissionDeniedFailure(),
        );
      });

      test('hashes like a copy of itself', () {
        expect(
          const PermissionDeniedFailure().hashCode,
          const PermissionDeniedFailure().hashCode,
        );
      });

      test('describes itself as a failure', () {
        expect(const PermissionDeniedFailure().toString(), contains('Failure'));
      });
    });

    group('TimeoutFailure', () {
      test('equals a copy of itself', () {
        expect(
          const TimeoutFailure(after: Duration(seconds: 5)),
          const TimeoutFailure(after: Duration(seconds: 5)),
        );
      });

      test('hashes like a copy of itself', () {
        expect(
          const TimeoutFailure(after: Duration(seconds: 5)).hashCode,
          const TimeoutFailure(after: Duration(seconds: 5)).hashCode,
        );
      });

      test('describes itself as a failure', () {
        expect(
          const TimeoutFailure(after: Duration(seconds: 5)).toString(),
          contains('Failure'),
        );
      });
    });

    group('StorageFailure', () {
      test('equals a copy of itself', () {
        expect(
          const StorageFailure(detail: 'disk'),
          const StorageFailure(detail: 'disk'),
        );
      });

      test('hashes like a copy of itself', () {
        expect(
          const StorageFailure(detail: 'disk').hashCode,
          const StorageFailure(detail: 'disk').hashCode,
        );
      });

      test('describes itself as a failure', () {
        expect(
          const StorageFailure(detail: 'disk').toString(),
          contains('Failure'),
        );
      });
    });

    group('UnavailableFailure', () {
      test('equals a copy of itself', () {
        expect(
          const UnavailableFailure(what: 'maps'),
          const UnavailableFailure(what: 'maps'),
        );
      });

      test('hashes like a copy of itself', () {
        expect(
          const UnavailableFailure(what: 'maps').hashCode,
          const UnavailableFailure(what: 'maps').hashCode,
        );
      });

      test('describes itself as a failure', () {
        expect(
          const UnavailableFailure(what: 'maps').toString(),
          contains('Failure'),
        );
      });
    });

    test('different failures are not equal', () {
      final failures = <Failure>{
        const NetworkFailure(detail: 'offline'),
        const DecodeFailure(detail: 'bad json'),
        const PermissionDeniedFailure(),
        const TimeoutFailure(after: Duration(seconds: 5)),
        const StorageFailure(detail: 'disk'),
        const UnavailableFailure(what: 'maps'),
      };

      expect(failures, hasLength(6));
    });
  });

  group('Ok', () {
    test('compares by value', () {
      expect(
        const Ok<int, Failure>(value: 1),
        const Ok<int, Failure>(value: 1),
      );
      expect(
        const Ok<int, Failure>(value: 1).hashCode,
        const Ok<int, Failure>(value: 1).hashCode,
      );
    });

    test('describes its value', () {
      expect(const Ok<int, Failure>(value: 1).toString(), 'Ok(1)');
    });

    test('chains with flatMap', () {
      const ok = Ok<int, Failure>(value: 2);

      final chained = ok.flatMap(
        transform: (value) => Ok<String, Failure>(value: '$value'),
      );

      expect(chained, const Ok<String, Failure>(value: '2'));
    });
  });

  group('Err', () {
    test('compares by value', () {
      expect(_err, const Err<int, Failure>(error: PermissionDeniedFailure()));
      expect(
        _err.hashCode,
        const Err<int, Failure>(error: PermissionDeniedFailure()).hashCode,
      );
    });

    test('describes its error', () {
      expect(_err.toString(), 'Err(PermissionDeniedFailure)');
    });

    test('short-circuits flatMap', () {
      final chained = _err.flatMap(
        transform: (value) => Ok<String, Failure>(value: '$value'),
      );

      expect(
        chained,
        const Err<String, Failure>(error: PermissionDeniedFailure()),
      );
    });

    test('folds to the error branch', () {
      expect(
        _err.fold(onOk: (value) => 'ok', onErr: (error) => 'err'),
        'err',
      );
    });
  });

  group('Loading', () {
    test('compares by value', () {
      expect(const Loading<int>(), const Loading<int>());
      expect(const Loading<int>().hashCode, const Loading<int>().hashCode);
    });

    test('describes itself', () {
      expect(const Loading<int>().toString(), 'Loading');
    });
  });

  group('Loaded', () {
    test('hashes by value', () {
      expect(
        const Loaded<int>(value: 2).hashCode,
        const Loaded<int>(value: 2).hashCode,
      );
    });

    test('describes its value', () {
      expect(const Loaded<int>(value: 2).toString(), 'Loaded(2)');
    });
  });

  group('Failed', () {
    test('compares by value', () {
      expect(
        _failed,
        const Failed<int>(failure: StorageFailure(detail: 'x')),
      );
      expect(
        _failed.hashCode,
        const Failed<int>(failure: StorageFailure(detail: 'x')).hashCode,
      );
    });

    test('describes its failure', () {
      expect(_failed.toString(), 'Failed(StorageFailure(x))');
    });

    test('keeps the failure when mapping', () {
      expect(
        const Failed<int>(
          failure: PermissionDeniedFailure(),
        ).map(transform: (value) => '$value'),
        const Failed<String>(failure: PermissionDeniedFailure()),
      );
    });
  });

  group('Instant', () {
    test('adds durations and measures gaps', () {
      final start = anInstant(hour: 10);

      final later = start.plus(duration: const Duration(minutes: 30));

      expect(later.since(other: start), const Duration(minutes: 30));
    });

    test('an earlier instant comes before', () {
      final start = anInstant(hour: 10);

      final later = start.plus(duration: const Duration(minutes: 30));

      expect(start.compareTo(other: later), Comparison.before);
    });

    test('a later instant comes after', () {
      final start = anInstant(hour: 10);

      final later = start.plus(duration: const Duration(minutes: 30));

      expect(later.compareTo(other: start), Comparison.after);
    });

    test('equal instants are the same', () {
      expect(
        anInstant(hour: 10).compareTo(other: anInstant(hour: 10)),
        Comparison.same,
      );
    });

    test('knows its epoch milliseconds', () {
      final start = anInstant(hour: 10);

      expect(start.epochMilliseconds, start.utc.millisecondsSinceEpoch);
    });
  });

  group('LocalDate extras', () {
    test('converts from a local DateTime', () {
      expect(_lateEvening(), aDate());
    });

    test('counts days', () {
      expect(_lateEvening().daysUntil(other: aDate(day: 12)), 2);
    });

    test('adds days across months', () {
      expect(_lateEvening().plusDays(days: 21), aDate(month: 10, day: 1));
    });

    test('a later date comes after', () {
      expect(
        aDate(day: 12).compareTo(other: _lateEvening()),
        Comparison.after,
      );
    });

    test('hashes and describes itself', () {
      expect(_lateEvening().hashCode, aDate().hashCode);
      expect(_lateEvening().toString(), '2026-09-10');
    });

    test('counts a whole month from a month end', () {
      expect(
        aDate(
          month: 3,
          day: 31,
        ).wholeMonthsUntil(other: aDate(month: 4, day: 30)),
        1,
      );
    });
  });

  group('LocalTime', () {
    test('formats as hours and minutes', () {
      expect(_lateTime.hhmm, '23:45');
    });

    test('adds and wraps around midnight', () {
      expect(
        _lateTime.plus(duration: const Duration(minutes: 30)),
        const LocalTime(hour: HourOfDay(0), minute: MinuteOfHour(15)),
      );
    });

    test('counts minutes since midnight', () {
      expect(_lateTime.minutesSinceMidnight, 23 * 60 + 45);
    });

    test('compares by value', () {
      expect(
        _lateTime,
        const LocalTime(hour: HourOfDay(23), minute: MinuteOfHour(45)),
      );
      expect(
        _lateTime.hashCode,
        const LocalTime(hour: HourOfDay(23), minute: MinuteOfHour(45)).hashCode,
      );
    });

    test('describes itself', () {
      expect(_lateTime.toString(), '23:45');
    });
  });

  group('AppVersion', () {
    test('versions compare by value', () {
      expect(aVersion(), aVersion());
      expect(aVersion().hashCode, aVersion().hashCode);
    });

    test('versions print pubspec form', () {
      expect(aVersion().toString(), '2.0.0+1120000001');
    });

    test('versions with another build differ', () {
      expect(aVersion(build: 2), isNot(aVersion()));
    });
  });

  group('Language', () {
    test('languages resolve from codes', () {
      expect(Language.fromCode(code: 'en'), Language.english);
    });

    test('unknown codes fall back to Danish', () {
      expect(Language.fromCode(code: 'xx'), Language.danish);
    });
  });
}

const Err<int, Failure> _err = Err<int, Failure>(
  error: PermissionDeniedFailure(),
);

const Failed<int> _failed = Failed<int>(failure: StorageFailure(detail: 'x'));

const LocalTime _lateTime = LocalTime(
  hour: HourOfDay(23),
  minute: MinuteOfHour(45),
);

LocalDate _lateEvening() =>
    LocalDate.fromDateTime(dateTime: DateTime(2026, 9, 10, 23, 59));
