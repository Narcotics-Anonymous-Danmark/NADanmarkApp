@Tags(['unit'])
library;

import 'package:feature_jft/feature_jft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('loading', () {
    test('loads the entry for the clock date', () async {
      final fixture = _Fixture(jft: _Jft.available);

      await fixture.load();

      expect(fixture.state, isA<Loaded<JftLookup>>());
      expect(fixture.found.entry.day, 10);
      expect(fixture.found.entry.month, DanishMonth.september);
    });

    test('a failing port becomes Failed', () async {
      final fixture = _Fixture(jft: _Jft.unavailable);

      await fixture.load();

      expect(fixture.state, isA<Failed<JftLookup>>());
    });
  });
}

enum _Jft { available, unavailable }

final class _Fixture {
  factory _Fixture({required _Jft jft}) {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    switch (jft) {
      case _Jft.available:
        break;
      case _Jft.unavailable:
        harness.jft.outcome = const Err(
          error: UnavailableFailure(what: 'asset'),
        );
    }
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  LoadResult<JftLookup> get state => _harness.read(jftControllerProvider);

  JftFound get found => switch (state) {
    Loaded<JftLookup>(:final value) => switch (value) {
      JftFound() => value,
      JftMissing() => throw StateError('no entry'),
    },
    Loading<JftLookup>() => throw StateError('loading'),
    Failed<JftLookup>() => throw StateError('failed'),
  };

  Future<void> load() => _harness.read(jftControllerProvider.notifier).load();
}
