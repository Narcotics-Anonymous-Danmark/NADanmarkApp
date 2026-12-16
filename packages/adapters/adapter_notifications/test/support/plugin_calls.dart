import 'package:flutter/services.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:timezone/timezone.dart' as tz;

enum PlatformAnswer { yes, no, unknown, throws }

enum PluginCall {
  initialize,
  areNotificationsEnabled,
  requestNotificationsPermission,
  checkPermissions,
  cancelAll,
}

enum DarwinPermission { alert, badge, sound }

bool? answerOf(PlatformAnswer answer) => switch (answer) {
  PlatformAnswer.yes => true,
  PlatformAnswer.no => false,
  PlatformAnswer.unknown => null,
  PlatformAnswer.throws => throw PlatformException(code: 'scripted'),
};

final class ScheduledCall {
  const ScheduledCall({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
  });

  final NotificationId id;
  final NotificationTitle title;
  final NotificationBody body;
  final tz.TZDateTime at;
}
