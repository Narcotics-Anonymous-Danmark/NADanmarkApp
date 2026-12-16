@Tags(['unit'])
library;

import 'package:na_ports/na_ports.dart';
import 'package:riverpod/misc.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {
  group('port providers', () {
    test('Ticker throws with its own name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: tickerProvider),
        _throwsUnbound(name: const _PortName('Ticker')),
      );
    });

    test('Scheduler throws with its own name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: schedulerProvider),
        _throwsUnbound(name: const _PortName('Scheduler')),
      );
    });

    test('EventBus throws with its own name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: eventBusProvider),
        _throwsUnbound(name: const _PortName('EventBus')),
      );
    });

    test('KeyValueStorePort throws with its own name until bound', () {
      final fixture = _Fixture();

      expect(
        () => fixture.read(port: keyValueStorePortProvider),
        _throwsUnbound(name: const _PortName('KeyValueStorePort')),
      );
    });
  });

  group('StoredValue', () {
    test('a stored string compares by value', () {
      expect(const StoredString(value: 'a'), const StoredString(value: 'a'));
      expect(
        const StoredString(value: 'a').hashCode,
        const StoredString(value: 'a').hashCode,
      );
    });

    test('a stored string describes itself', () {
      expect(const StoredString(value: 'a').toString(), 'StoredString(a)');
    });

    test('nothing stored compares by value', () {
      expect(const NothingStored(), const NothingStored());
      expect(const NothingStored().hashCode, const NothingStored().hashCode);
    });

    test('nothing stored describes itself', () {
      expect(const NothingStored().toString(), 'NothingStored');
    });

    test('a stored string differs from nothing stored', () {
      expect(const StoredString(value: 'a'), isNot(const NothingStored()));
    });
  });
}

extension type const _PortName(String value) {}

Matcher _throwsUnbound({required _PortName name}) => throwsA(
  isA<ProviderException>().having(
    (wrapped) => wrapped.exception.toString(),
    'message',
    contains('${name.value} is not bound'),
  ),
);

final class _Fixture {
  factory _Fixture() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return _Fixture._(container: container);
  }

  const _Fixture._({required ProviderContainer container})
    : _container = container;

  final ProviderContainer _container;

  void read({required ProviderListenable<Object> port}) =>
      _container.read(port);
}
