import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:timezone/timezone.dart' as tz;

import 'plugin_calls.dart';

final class IosPluginMimic extends IOSFlutterLocalNotificationsPlugin {
  IosPluginMimic({
    this.enabled = PlatformAnswer.no,
    this.request = PlatformAnswer.yes,
  });

  final PlatformAnswer enabled;
  final PlatformAnswer request;
  final List<PluginCall> calls = [];
  final List<ScheduledCall> scheduled = [];
  final List<DarwinInitializationSettings> initialisedWith = [];
  Set<DarwinPermission> requested = const {};

  @override
  Future<bool?> initialize({
    required DarwinInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    calls.add(PluginCall.initialize);
    initialisedWith.add(settings);
    return true;
  }

  @override
  Future<NotificationsEnabledOptions?> checkPermissions() async {
    calls.add(PluginCall.checkPermissions);
    return switch (answerOf(enabled)) {
      final bool isEnabled => NotificationsEnabledOptions(
        isEnabled: isEnabled,
        isAlertEnabled: isEnabled,
        isBadgeEnabled: isEnabled,
        isSoundEnabled: isEnabled,
        isProvisionalEnabled: false,
        isCriticalEnabled: false,
        isProvidesAppNotificationSettingsEnabled: false,
      ),
      null => null,
    };
  }

  @override
  Future<bool?> requestPermissions({
    bool sound = false,
    bool alert = false,
    bool badge = false,
    bool provisional = false,
    bool critical = false,
    bool carPlay = false,
    bool providesAppNotificationSettings = false,
  }) async {
    requested = {
      if (alert) DarwinPermission.alert,
      if (badge) DarwinPermission.badge,
      if (sound) DarwinPermission.sound,
    };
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
    DarwinNotificationDetails? notificationDetails,
  }) async {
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
