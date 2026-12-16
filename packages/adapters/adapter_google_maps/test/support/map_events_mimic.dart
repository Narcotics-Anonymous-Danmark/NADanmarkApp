import 'package:na_kernel/na_kernel.dart';
import 'package:na_ports/na_ports.dart';
import 'package:na_testing/na_testing.dart';

final class MapEventsMimic implements MapEvents {
  final List<MapHandle> handles = [];
  final List<MapCamera> moves = [];
  final List<MarkerKey> taps = [];
  CallCount idles = const CallCount(0);

  @override
  void created({required MapHandle handle}) => handles.add(handle);

  @override
  void cameraMoved({required MapCamera camera}) => moves.add(camera);

  @override
  void cameraIdle() => idles = idles.next;

  @override
  void markerTapped({required MarkerKey marker}) => taps.add(marker);
}
