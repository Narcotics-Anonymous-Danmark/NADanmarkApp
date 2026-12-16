import 'package:na_testing/src/builders/test_values.dart';

final class TapRecorderMimic {
  CallCount taps = const CallCount(0);

  void record() => taps = taps.next;
}
