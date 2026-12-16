import 'package:patrol/patrol.dart';
import 'package:patrol_finders/patrol_finders.dart' show PatrolTester;

const _underPatrolRunner = bool.hasEnvironment('PATROL_APP_PACKAGE_NAME');

void patrolScenario(
  String description,
  Future<void> Function(PatrolTester $) body,
) {
  if (_underPatrolRunner) {
    patrolTest(description, body);
  } else {
    patrolWidgetTest(description, body);
  }
}

void patrolDeviceScenario(
  String description,
  Future<void> Function(PatrolIntegrationTester $) body,
) {
  if (_underPatrolRunner) {
    patrolTest(description, body);
  }
}
