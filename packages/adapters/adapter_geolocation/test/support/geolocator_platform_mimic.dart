import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:na_kernel/na_kernel.dart';

extension type const AccuracyMetres(double value) {}

enum LocationServicesState { enabled, disabled }

sealed class PositionAnswer {
  const PositionAnswer();
}

final class PositionAnswered extends PositionAnswer {
  const PositionAnswered({required this.position});

  factory PositionAnswered.at({
    Latitude latitude = const Latitude(56.15),
    Longitude longitude = const Longitude(10.2),
    AccuracyMetres accuracy = const AccuracyMetres(15),
  }) => PositionAnswered(
    position: Position(
      latitude: latitude.value,
      longitude: longitude.value,
      timestamp: DateTime.utc(2026, 10, 7),
      accuracy: accuracy.value,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    ),
  );

  final Position position;
}

final class PositionFailed extends PositionAnswer {
  const PositionFailed({required this.error});

  final Exception error;
}

sealed class PermissionCheck {
  const PermissionCheck();
}

final class PermissionWorks extends PermissionCheck {
  const PermissionWorks();
}

final class PermissionFails extends PermissionCheck {
  const PermissionFails({required this.error});

  final Exception error;
}

final class GeolocatorPlatformMimic extends GeolocatorPlatform {
  GeolocatorPlatformMimic({
    required this.permission,
    required this.promptAnswer,
    required this.services,
    required this.answer,
    required this.permissionCheck,
  });

  LocationPermission permission;
  final LocationPermission promptAnswer;
  final LocationServicesState services;
  final PositionAnswer answer;
  final PermissionCheck permissionCheck;
  final List<LocationSettings> positionRequests = [];

  @override
  Future<LocationPermission> checkPermission() async =>
      switch (permissionCheck) {
        PermissionFails(:final error) => throw error,
        PermissionWorks() => permission,
      };

  @override
  Future<LocationPermission> requestPermission() async =>
      switch (permissionCheck) {
        PermissionFails(:final error) => throw error,
        PermissionWorks() => permission = promptAnswer,
      };

  @override
  Future<bool> isLocationServiceEnabled() async => switch (services) {
    LocationServicesState.enabled => true,
    LocationServicesState.disabled => false,
  };

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    positionRequests.add(switch (locationSettings) {
      final LocationSettings settings => settings,
      null => const LocationSettings(),
    });
    return switch (answer) {
      PositionAnswered(:final position) => position,
      PositionFailed(:final error) => throw error,
    };
  }
}
