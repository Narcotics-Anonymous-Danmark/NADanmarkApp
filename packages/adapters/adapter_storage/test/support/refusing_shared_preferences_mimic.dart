import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final class RefusingSharedPreferencesMimic
    extends SharedPreferencesAsyncPlatform {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw Exception('disk full: ${invocation.memberName}');
}
