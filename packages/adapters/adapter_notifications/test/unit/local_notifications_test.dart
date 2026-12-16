@Tags(['unit'])
library;

import 'package:adapter_notifications/adapter_notifications.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:riverpod/riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../support/android_plugin_mimic.dart';
import '../support/ios_plugin_mimic.dart';
import '../support/other_platform_mimic.dart';
import '../support/plugin_calls.dart';

void main() {
  group('Android', () {
    group('access', () {
      test('enabled notifications are granted without asking', () async {
        final fixture = _Fixture.android(enabled: PlatformAnswer.yes);

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.granted);
        expect(fixture.platform.calls, [
          PluginCall.initialize,
          PluginCall.areNotificationsEnabled,
        ]);
      });

      test('initialisation uses the Android icon', () async {
        final fixture = _Fixture.android(enabled: PlatformAnswer.yes);

        await fixture.ensureAccess();

        expect(
          fixture.platform.initialisedWith.single.defaultIcon,
          LocalNotifications.androidIcon.resource,
        );
      });

      test('disabled notifications are refused when the request is', () async {
        final fixture = _Fixture.android(request: PlatformAnswer.no);

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.refused);
      });

      test('disabled notifications are requested once per run', () async {
        final fixture = _Fixture.android(request: PlatformAnswer.no);

        await fixture.ensureAccess();
        final second = await fixture.ensureAccess();

        expect(second, NotificationAccess.refused);
        expect(
          fixture.platform.calls.where(
            (call) => call == PluginCall.requestNotificationsPermission,
          ),
          hasLength(1),
        );
      });

      test('the plugin is initialised once per run', () async {
        final fixture = _Fixture.android(request: PlatformAnswer.no);

        await fixture.ensureAccess();
        await fixture.ensureAccess();

        expect(
          fixture.platform.calls.where((call) => call == PluginCall.initialize),
          hasLength(1),
        );
      });

      test('a granted request is granted', () async {
        final fixture = _Fixture.android();

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.granted);
      });

      test('an unknown request answer is refused', () async {
        final fixture = _Fixture.android(
          enabled: PlatformAnswer.unknown,
          request: PlatformAnswer.unknown,
        );

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.refused);
      });

      test('a platform error while asking is refused', () async {
        final fixture = _Fixture.android(enabled: PlatformAnswer.throws);

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.refused);
      });
    });

    group('replacing', () {
      test('succeeds with the number of scheduled notifications', () async {
        final fixture = _Fixture.android();

        final outcome = await fixture.replaceAll(ids: _twoIds);

        expect(
          outcome,
          const Ok<ScheduledCount, UnavailableFailure>(
            value: ScheduledCount(2),
          ),
        );
      });

      test('cancels everything before scheduling', () async {
        final fixture = _Fixture.android();

        await fixture.replaceAll(ids: _twoIds);

        expect(fixture.platform.calls, [
          PluginCall.initialize,
          PluginCall.cancelAll,
        ]);
      });

      test('schedules the exact instants with their texts', () async {
        final fixture = _Fixture.android();

        await fixture.replaceAll(ids: _twoIds);

        final first = fixture.platform.scheduled.first;
        expect(first.id, const NotificationId(1));
        expect(first.title, const NotificationTitle('Cleanday - Anna'));
        expect(
          first.body,
          const NotificationBody('Congratulations on 60 days'),
        );
        expect(first.at.toUtc(), DateTime.utc(2026, 10, 10, 8));
        expect(first.at.location, tz.UTC);
      });

      test('uses the Cleanday channel and the Android icon', () async {
        final fixture = _Fixture.android();

        await fixture.replaceAll(ids: _twoIds);

        final details = fixture.platform.details.first;
        expect(details.channelId, LocalNotifications.channelId.value);
        expect(details.channelName, _channel.text);
        expect(details.icon, LocalNotifications.androidIcon.resource);
      });

      test('schedules inexact while idle', () async {
        final fixture = _Fixture.android();

        await fixture.replaceAll(ids: _twoIds);

        expect(fixture.platform.modes.toSet(), {
          AndroidScheduleMode.inexactAllowWhileIdle,
        });
      });

      test('an empty plan succeeds with nothing scheduled', () async {
        final fixture = _Fixture.android();

        final outcome = await fixture.replaceAll(ids: const []);

        expect(
          outcome,
          const Ok<ScheduledCount, UnavailableFailure>(
            value: ScheduledCount(0),
          ),
        );
      });

      test('an empty plan only cancels', () async {
        final fixture = _Fixture.android();

        await fixture.replaceAll(ids: const []);

        expect(fixture.platform.calls, [
          PluginCall.initialize,
          PluginCall.cancelAll,
        ]);
        expect(fixture.platform.scheduled, isEmpty);
      });

      test('a platform failure while scheduling is unavailable', () async {
        final fixture = _Fixture.android(scheduling: PlatformAnswer.throws);

        final outcome = await fixture.replaceAll(ids: _twoIds);

        expect(outcome, isA<Err<ScheduledCount, UnavailableFailure>>());
      });
    });
  });

  group('iOS', () {
    group('access', () {
      test('already enabled notifications are granted', () async {
        final fixture = _Fixture.ios(enabled: PlatformAnswer.yes);

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.granted);
      });

      test('initialises without prompting', () async {
        final fixture = _Fixture.ios(enabled: PlatformAnswer.yes);

        await fixture.ensureAccess();

        expect(fixture.platform.calls, [
          PluginCall.initialize,
          PluginCall.checkPermissions,
        ]);
        final settings = fixture.platform.initialisedWith.single;
        expect(
          [
            settings.requestAlertPermission,
            settings.requestSoundPermission,
            settings.requestBadgePermission,
          ],
          everyElement(isFalse),
        );
        expect(fixture.platform.requested, isEmpty);
      });

      test('asks for alert, badge and sound once', () async {
        final fixture = _Fixture.ios(enabled: PlatformAnswer.unknown);

        final access = await fixture.ensureAccess();

        expect(access, NotificationAccess.granted);
        expect(fixture.platform.requested, DarwinPermission.values.toSet());
      });

      test('a refused prompt is refused and not repeated', () async {
        final fixture = _Fixture.ios(request: PlatformAnswer.no);

        final first = await fixture.ensureAccess();
        final second = await fixture.ensureAccess();

        expect(first, NotificationAccess.refused);
        expect(second, NotificationAccess.refused);
      });
    });

    test('schedules with the same instants', () async {
      final fixture = _Fixture.ios();

      await fixture.replaceAll(ids: const [NotificationId(3)]);

      expect(fixture.platform.calls.last, PluginCall.cancelAll);
      expect(fixture.platform.scheduled.single.id, const NotificationId(3));
      expect(
        fixture.platform.scheduled.single.at.toUtc(),
        DateTime.utc(2026, 10, 10, 8),
      );
    });
  });

  group('other platforms', () {
    test('are unsupported', () async {
      final fixture = _Fixture.other();

      final access = await fixture.ensureAccess();

      expect(access, NotificationAccess.unsupported);
    });

    test('schedule nothing', () async {
      final fixture = _Fixture.other();

      final outcome = await fixture.replaceAll(
        ids: const [NotificationId(1)],
      );

      expect(
        outcome,
        const Ok<ScheduledCount, UnavailableFailure>(value: ScheduledCount(0)),
      );
    });
  });

  test('notificationsOverrides binds the port', () {
    final fixture = _Fixture.android();

    final container = fixture.overriddenContainer();

    expect(
      container.read(notificationsPortProvider),
      isA<LocalNotifications>(),
    );
  });
}

const _channel = NotificationChannelName('Cleanday');

const _twoIds = [NotificationId(1), NotificationId(2)];

final class _Fixture<P extends FlutterLocalNotificationsPlatform> {
  _Fixture._({required this.platform})
    : adapter = LocalNotifications(platform: platform);

  static _Fixture<AndroidPluginMimic> android({
    PlatformAnswer enabled = PlatformAnswer.no,
    PlatformAnswer request = PlatformAnswer.yes,
    PlatformAnswer scheduling = PlatformAnswer.yes,
  }) => _Fixture._(
    platform: AndroidPluginMimic(
      enabled: enabled,
      request: request,
      scheduling: scheduling,
    ),
  );

  static _Fixture<IosPluginMimic> ios({
    PlatformAnswer enabled = PlatformAnswer.no,
    PlatformAnswer request = PlatformAnswer.yes,
  }) => _Fixture._(
    platform: IosPluginMimic(enabled: enabled, request: request),
  );

  static _Fixture<OtherPlatformMimic> other() =>
      _Fixture._(platform: OtherPlatformMimic());

  final P platform;
  final LocalNotifications adapter;

  Future<NotificationAccess> ensureAccess() => adapter.ensureAccess();

  Future<Outcome<ScheduledCount, UnavailableFailure>> replaceAll({
    required List<NotificationId> ids,
  }) => adapter.replaceAll(
    channel: _channel,
    notifications: [for (final id in ids) _planned(id: id)],
  );

  ProviderContainer overriddenContainer() {
    final container = ProviderContainer(
      overrides: notificationsOverrides(platform: platform),
    );
    addTearDown(container.dispose);
    return container;
  }
}

PlannedNotification _planned({required NotificationId id}) =>
    PlannedNotification(
      id: id,
      at: Instant(DateTime.utc(2026, 10, 10, 8)),
      title: const NotificationTitle('Cleanday - Anna'),
      body: const NotificationBody('Congratulations on 60 days'),
    );
