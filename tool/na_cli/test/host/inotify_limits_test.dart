@Tags(['unit'])
library;

import 'package:na_cli/src/host/inotify_limits.dart';
import 'package:test/test.dart';

void main() {
  group('healthy', () {
    test('when instances have headroom and watches are plenty', () {
      const limits = InotifyLimits(
        maxInstances: 1024,
        instancesInUse: 150,
        maxWatches: 1048576,
      );

      expect(limits.verdict, isA<InotifyHealthy>());
    });
  });

  group('exhausted', () {
    test('when fewer than 16 instances remain or watches are low', () {
      expect(
        _exhausted.verdict,
        isA<InotifyExhausted>().having(
          (final verdict) => verdict.reasons,
          'reasons',
          hasLength(2),
        ),
      );
    });

    test('suggests raising the instance limit now', () {
      expect(
        _exhausted.verdict,
        isA<InotifyExhausted>().having(
          (final verdict) => verdict.fix.first,
          'first fix',
          contains('sudo sysctl -w fs.inotify.max_user_instances=1024'),
        ),
      );
    });

    test('suggests persisting the limits', () {
      expect(
        _exhausted.verdict,
        isA<InotifyExhausted>().having(
          (final verdict) => verdict.fix.last,
          'last fix',
          contains('/etc/sysctl.d/60-na-inotify.conf'),
        ),
      );
    });
  });
}

const InotifyLimits _exhausted = InotifyLimits(
  maxInstances: 128,
  instancesInUse: 120,
  maxWatches: 65536,
);
