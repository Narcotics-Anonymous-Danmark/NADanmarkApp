@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Outcome', () {
    test('maps the ok value', () {
      const outcome = Ok<int, Failure>(value: 2);

      final mapped = outcome.map(transform: (value) => value * 2);

      expect(mapped, const Ok<int, Failure>(value: 4));
    });

    test('keeps the error when mapping', () {
      const outcome = Err<int, Failure>(error: PermissionDeniedFailure());

      final mapped = outcome.map(transform: (value) => value * 2);

      expect(
        mapped,
        const Err<int, Failure>(error: PermissionDeniedFailure()),
      );
    });

    test('folds both branches', () {
      const ok = Ok<int, Failure>(value: 1);

      final folded = ok.fold(
        onOk: (value) => 'ok $value',
        onErr: (_) => 'err',
      );

      expect(folded, 'ok 1');
    });
  });

  group('LoadResult', () {
    test('is loaded from an ok outcome', () {
      expect(
        LoadResult.fromOutcome(outcome: const Ok<int, Failure>(value: 3)),
        const Loaded<int>(value: 3),
      );
    });

    test('is failed from an error outcome', () {
      expect(
        LoadResult.fromOutcome(
          outcome: const Err<int, Failure>(
            error: TimeoutFailure(after: Duration(seconds: 1)),
          ),
        ),
        const Failed<int>(failure: TimeoutFailure(after: Duration(seconds: 1))),
      );
    });

    test('maps loaded values', () {
      expect(
        const Loaded<int>(value: 1).map(transform: (value) => '$value'),
        const Loaded<String>(value: '1'),
      );
    });

    test('keeps loading when mapping', () {
      expect(
        const Loading<int>().map(transform: (value) => '$value'),
        const Loading<String>(),
      );
    });
  });
}
