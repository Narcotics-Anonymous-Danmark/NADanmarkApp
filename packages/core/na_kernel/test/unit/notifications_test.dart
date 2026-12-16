@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/dates.dart';

void main() {
  group('planned notifications', () {
    test('compare by value', () {
      expect(_planned(), _planned());
    });

    test('hash alike when equal', () {
      expect(_planned().hashCode, _planned().hashCode);
    });

    test('with another id differ', () {
      expect(_planned(), isNot(_planned(id: const NotificationId(2))));
    });

    test('describe their title', () {
      expect(_planned().toString(), contains('Cleanday - Anna'));
    });
  });

  group('failures', () {
    test('a failed schedule is reported with its cause', () {
      const event = NotificationsFailed(
        failure: UnavailableFailure(what: 'plugin'),
      );

      expect(event.failure, const UnavailableFailure(what: 'plugin'));
    });
  });
}

PlannedNotification _planned({NotificationId id = const NotificationId(1)}) =>
    PlannedNotification(
      id: id,
      at: anInstant(),
      title: const NotificationTitle('Cleanday - Anna'),
      body: const NotificationBody('Congratulations on 90 days'),
    );
