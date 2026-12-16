@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Located', () {
    test('equals a fix at the same point', () {
      expect(const Located(point: _aarhus), const Located(point: _aarhus));
      expect(
        const Located(point: _aarhus).hashCode,
        const Located(point: _aarhus).hashCode,
      );
    });

    test('differs by point', () {
      expect(
        const Located(point: _aarhus),
        isNot(const Located(point: GeoPoint.searchFallback)),
      );
    });

    test('describes itself', () {
      expect(const Located(point: _aarhus).toString(), isNotEmpty);
    });
  });

  group('Position fixes without a point', () {
    test('equal a fix of the same kind', () {
      expect(const ServicesOff(), const ServicesOff());
      expect(const ServicesOff().hashCode, const ServicesOff().hashCode);
      expect(const AccessRefused(), const AccessRefused());
      expect(const AccessRefused().hashCode, const AccessRefused().hashCode);
      expect(const NoFix(), const NoFix());
      expect(const NoFix().hashCode, const NoFix().hashCode);
    });

    test('differ by kind', () {
      expect(const ServicesOff(), isNot(const AccessRefused()));
      expect(const AccessRefused(), isNot(const NoFix()));
      expect(const NoFix(), isNot(const ServicesOff()));
    });

    test('describe themselves', () {
      expect(const ServicesOff().toString(), isNotEmpty);
      expect(const AccessRefused().toString(), isNotEmpty);
      expect(const NoFix().toString(), isNotEmpty);
    });
  });

  group('Search origins', () {
    test('a device position equals one at the same point', () {
      expect(
        const DevicePosition(point: _aarhus),
        const DevicePosition(point: _aarhus),
      );
      expect(
        const DevicePosition(point: _aarhus).hashCode,
        const DevicePosition(point: _aarhus).hashCode,
      );
    });

    test('a device position differs from the default position', () {
      expect(
        const DevicePosition(point: _aarhus),
        isNot(const DefaultPosition()),
      );
    });

    test('a device position differs by point', () {
      expect(
        const DefaultPosition(),
        isNot(const DevicePosition(point: GeoPoint.searchFallback)),
      );
    });

    test('the default position equals itself', () {
      expect(const DefaultPosition(), const DefaultPosition());
      expect(
        const DefaultPosition().hashCode,
        const DefaultPosition().hashCode,
      );
    });

    test('describe themselves', () {
      expect(const DevicePosition(point: _aarhus).toString(), isNotEmpty);
      expect(const DefaultPosition().toString(), isNotEmpty);
    });

    test('the default position resolves to the legacy coordinates', () {
      final point = const DefaultPosition().point;

      expect(point.latitude, const Latitude(55.476224));
      expect(point.longitude, const Longitude(8.4606976));
    });

    test('a device position resolves to its own point', () {
      expect(const DevicePosition(point: _aarhus).point, _aarhus);
    });
  });

  group('Busy spans', () {
    test('a new span is open', () {
      final fixture = _Fixture();

      final span = fixture.beginLocating();

      expect(span.state, BusySpanState.open);
    });

    test('a span ended twice is ended', () {
      final fixture = _Fixture();
      final span = fixture.beginLocating()
        ..end()
        ..end();

      expect(span.state, BusySpanState.ended);
    });

    test(
      'a span publishes one start and one end however often it ends',
      () async {
        final fixture = _Fixture();
        fixture.beginLocating()
          ..end()
          ..end();

        expect(await fixture.published(), [
          isA<BusyStarted>(),
          isA<BusyEnded>(),
        ]);
      },
    );

    test('a span ends with the activity it started with', () async {
      final fixture = _Fixture();
      fixture.beginLocating().end();

      expect(
        (await fixture.published()).whereType<BusyEnded>().single.activity,
        BusyActivity.locating,
      );
    });
  });
}

const GeoPoint _aarhus = GeoPoint(
  latitude: Latitude(56.15),
  longitude: Longitude(10.2),
);

final class _Fixture {
  factory _Fixture() {
    final bus = BroadcastEventBus();
    final seen = <DomainEvent>[];
    final subscription = bus.all.listen(seen.add);
    addTearDown(() async {
      await subscription.cancel();
      await bus.dispose();
    });
    return _Fixture._(bus: bus, seen: seen);
  }

  _Fixture._({required BroadcastEventBus bus, required List<DomainEvent> seen})
    : _bus = bus,
      _seen = seen;

  final BroadcastEventBus _bus;
  final List<DomainEvent> _seen;

  BusySpan beginLocating() =>
      BusyTracker(bus: _bus).begin(activity: BusyActivity.locating);

  Future<List<DomainEvent>> published() async {
    await pumpEventQueue();
    return List.unmodifiable(_seen);
  }
}
