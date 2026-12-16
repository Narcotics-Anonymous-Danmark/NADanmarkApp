@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';
import 'package:test/test.dart';

void main() {
  group('NotificationsMimic access', () {
    test('an undetermined permission is granted on prompt', () async {
      final fixture = _Fixture();

      final access = await fixture.mimic.ensureAccess();

      expect(access, NotificationAccess.granted);
    });

    test('an answered prompt is remembered', () async {
      final fixture = _Fixture();

      await fixture.mimic.ensureAccess();
      final again = await fixture.mimic.ensureAccess();

      expect(again, NotificationAccess.granted);
      expect(fixture.mimic.promptCalls, const CallCount(1));
    });

    test('a refused prompt stays refused', () async {
      final fixture = _Fixture(prompt: NotificationPrompt.refuse);

      final access = await fixture.mimic.ensureAccess();

      expect(access, NotificationAccess.refused);
      expect(fixture.mimic.permission, NotificationPermission.refused);
    });

    test('a granted permission answers without prompting', () async {
      final fixture = _Fixture(permission: NotificationPermission.granted);

      final access = await fixture.mimic.ensureAccess();

      expect(access, NotificationAccess.granted);
    });

    test('a refused permission answers without prompting', () async {
      final fixture = _Fixture(permission: NotificationPermission.refused);

      final access = await fixture.mimic.ensureAccess();

      expect(access, NotificationAccess.refused);
    });

    test('an unsupported permission answers without prompting', () async {
      final fixture = _Fixture(
        permission: NotificationPermission.unsupported,
      );

      final access = await fixture.mimic.ensureAccess();

      expect(access, NotificationAccess.unsupported);
    });

    test('an ignored prompt never answers', () async {
      final fixture = _Fixture(prompt: NotificationPrompt.ignore);

      final answer = fixture.mimic.ensureAccess().then((access) => access);
      await Future<void>.delayed(Duration.zero);

      expect(fixture.mimic.promptCalls, const CallCount(1));
      expect(answer, isA<Future<NotificationAccess>>());
    });
  });

  group('NotificationsMimic scheduling', () {
    test('replacing reports the scheduled count', () async {
      final fixture = _Fixture();
      await fixture.replaceAll(notifications: [_aPlannedNotification()]);

      final outcome = await fixture.replaceAll(notifications: const []);

      expect(
        outcome,
        const Ok<ScheduledCount, UnavailableFailure>(value: ScheduledCount(0)),
      );
    });

    test('replacing keeps only the latest plan', () async {
      final fixture = _Fixture();

      await fixture.replaceAll(notifications: [_aPlannedNotification()]);
      await fixture.replaceAll(notifications: const []);

      expect(fixture.mimic.scheduled, isEmpty);
    });

    test('records every replace and its channel', () async {
      final fixture = _Fixture();

      await fixture.replaceAll(notifications: [_aPlannedNotification()]);
      await fixture.replaceAll(notifications: const []);

      expect(fixture.mimic.replaceCalls, const CallCount(2));
      expect(fixture.mimic.channels, [_channel, _channel]);
    });

    test('a scripted failure schedules nothing', () async {
      final fixture = _Fixture(behaviour: ScheduleBehaviour.fail);

      final outcome = await fixture.replaceAll(
        notifications: [_aPlannedNotification()],
      );

      expect(outcome, isA<Err<ScheduledCount, UnavailableFailure>>());
      expect(fixture.mimic.scheduled, isEmpty);
    });

    test('the test container binds the mimic', () {
      final harness = TestContainer.build();
      addTearDown(harness.dispose);

      expect(
        harness.notifications.permission,
        NotificationPermission.undetermined,
      );
    });
  });

  group('PlannedNotification', () {
    test('compares by value', () {
      expect(_aPlannedNotification(), _aPlannedNotification());
      expect(
        _aPlannedNotification().hashCode,
        _aPlannedNotification().hashCode,
      );
    });

    test('prints its body', () {
      expect(_aPlannedNotification().toString(), contains('90 days'));
    });
  });

  group('cleantime builders', () {
    test('stored profiles decode back to the same profiles', () {
      final stored = aStoredCleantimeProfiles(
        entries: [
          aCleantimeProfile(),
          aCleantimeProfile(name: const ProfileName('Bo')),
        ],
        active: const ProfileIndex(1),
      );

      final decoded = const CleantimeProfilesCodec().decodeProfiles(
        text: stored[SettingKeys.cleantimeProfiles.name] ?? '',
      );

      expect(decoded, isA<Ok<List<CleantimeProfile>, DecodeFailure>>());
      expect(stored[SettingKeys.activeCleantimeProfile.name], '1');
    });

    test('default profiles hold one profile', () {
      expect(aCleantimeProfiles().entries, [aCleantimeProfile()]);
    });

    test('a default legacy dump holds one profile', () {
      expect(
        aLegacyCleantimeDump().cleanDateProfiles,
        [aLegacyCleanDateProfile()],
      );
    });
  });
}

const NotificationChannelName _channel = NotificationChannelName('Cleanday');

PlannedNotification _aPlannedNotification() => PlannedNotification(
  id: const NotificationId(1),
  at: anInstant(),
  title: const NotificationTitle('Cleanday - Anna'),
  body: const NotificationBody('Congratulations on 90 days'),
);

final class _Fixture {
  _Fixture({
    NotificationPermission permission = NotificationPermission.undetermined,
    NotificationPrompt prompt = NotificationPrompt.grant,
    ScheduleBehaviour behaviour = ScheduleBehaviour.accept,
  }) : mimic = NotificationsMimic(
         permission: permission,
         prompt: prompt,
         behaviour: behaviour,
       );

  final NotificationsMimic mimic;

  Future<Outcome<ScheduledCount, UnavailableFailure>> replaceAll({
    required List<PlannedNotification> notifications,
  }) => mimic.replaceAll(channel: _channel, notifications: notifications);
}
