import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:timezone/timezone.dart' as tz;

import 'plugin_calls.dart';

final class AndroidPluginMimic extends AndroidFlutterLocalNotificationsPlugin {
  AndroidPluginMimic({
    this.enabled = PlatformAnswer.no,
    this.request = PlatformAnswer.yes,
    this.scheduling = PlatformAnswer.yes,
  });

  final PlatformAnswer enabled;
  final PlatformAnswer request;
  final PlatformAnswer scheduling;
  final List<PluginCall> calls = [];
  final List<ScheduledCall> scheduled = [];
  final List<AndroidScheduleMode> modes = [];
  final List<AndroidNotificationDetails> details = [];
  final List<AndroidInitializationSettings> initialisedWith = [];

  @override
  Future<bool> initialize({
    required AndroidInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    calls.add(PluginCall.initialize);
    initialisedWith.add(settings);
    return true;
  }

  @override
  Future<bool?> areNotificationsEnabled() async {
    calls.add(PluginCall.areNotificationsEnabled);
    return answerOf(enabled);
  }

  @override
  Future<bool?> requestNotificationsPermission() async {
    calls.add(PluginCall.requestNotificationsPermission);
    return answerOf(request);
  }

  @override
  Future<void> cancelAll() async => calls.add(PluginCall.cancelAll);

  @override
  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
    AndroidNotificationDetails? notificationDetails,
    AndroidScheduleMode scheduleMode = AndroidScheduleMode.exact,
  }) async {
    answerOf(scheduling);
    modes.add(scheduleMode);
    if (notificationDetails case final AndroidNotificationDetails given) {
      details.add(given);
    }
    scheduled.add(
      ScheduledCall(
        id: NotificationId(id),
        title: NotificationTitle(title ?? ''),
        body: NotificationBody(body ?? ''),
        at: scheduledDate,
      ),
    );
  }
}
