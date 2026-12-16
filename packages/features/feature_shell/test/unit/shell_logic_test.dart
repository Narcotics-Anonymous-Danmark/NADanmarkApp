@Tags(['unit'])
library;

import 'dart:async';

import 'package:feature_media_player/feature_media_player.dart';
import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  group('BackRule', () {
    test('closes an open menu first', () {
      expect(
        const BackRule().resolve(
          location: const RoutePath('/settings'),
          menu: NaDrawerVisibility.open,
        ),
        isA<CloseMenu>(),
      );
    });

    test('book pages return to the audiobooks list', () {
      expect(
        const BackRule().resolve(
          location: const RoutePath('/basic-text'),
          menu: NaDrawerVisibility.closed,
        ),
        isA<PopToParent>().having(
          (b) => b.parent,
          'parent',
          const RoutePath('/audiobooks'),
        ),
      );
    });

    test('other pages go home', () {
      expect(
        const BackRule().resolve(
          location: const RoutePath('/settings'),
          menu: NaDrawerVisibility.closed,
        ),
        isA<GoHome>(),
      );
    });

    test('home leaves the app', () {
      expect(
        const BackRule().resolve(
          location: const RoutePath('/home'),
          menu: NaDrawerVisibility.closed,
        ),
        isA<LeaveApp>(),
      );
    });
  });

  group('Sub-pages', () {
    test('a municipality page goes back to the meeting list', () {
      expect(
        const BackRule().resolve(
          location: const RoutePath('/listfull/Aarhus'),
          menu: NaDrawerVisibility.closed,
        ),
        isA<PopToParent>().having(
          (rule) => rule.parent,
          'parent',
          MenuDestination.meetings.path,
        ),
      );
    });

    test('the menu entry stays selected on its sub-pages', () {
      expect(
        MenuDestination.meetings.selectionAt(
          location: const RoutePath('/listfull/K%C3%B8benhavn'),
        ),
        NaSelection.selected,
      );
    });

    test('the menu entry is selected on its own page', () {
      expect(
        MenuDestination.meetings.selectionAt(
          location: MenuDestination.meetings.path,
        ),
        NaSelection.selected,
      );
    });

    test('a page that only starts with the same text is not a sub-page', () {
      expect(
        MenuDestination.meetings.selectionAt(
          location: const RoutePath('/listfullness'),
        ),
        NaSelection.unselected,
      );
    });

    test('other menu entries are not selected on the sub-pages', () {
      expect(
        MenuDestination.home.selectionAt(
          location: const RoutePath('/listfull/Aarhus'),
        ),
        NaSelection.unselected,
      );
    });

    test('an unknown parent falls back to home', () {
      expect(
        MenuDestination.parentOf(location: const RoutePath('/nowhere/x')),
        MenuDestination.home.path,
      );
    });
  });

  group('GlobalLoading', () {
    test('never goes negative', () {
      final fixture = _Fixture()
        ..dismiss()
        ..present(text: _locating)
        ..dismiss();

      expect(fixture.loading, const LoadingIdle());
    });

    test('counts presentations and shows the latest text', () {
      final fixture = _Fixture()
        ..present(text: _locating)
        ..present(text: _finding);

      expect(
        fixture.loading,
        LoadingActive(count: 2, status: LoadingText(text: _finding.value)),
      );
    });

    test('stays active until every presentation is dismissed', () {
      final fixture = _Fixture()
        ..present(text: _locating)
        ..present(text: _finding)
        ..dismiss();

      expect(fixture.loading, isA<LoadingActive>());
    });

    test('is idle once every presentation is dismissed', () {
      final fixture = _Fixture()
        ..present(text: _locating)
        ..present(text: _finding)
        ..dismiss()
        ..dismiss();

      expect(fixture.loading, const LoadingIdle());
    });
  });

  group('busy events', () {
    test('a busy activity presents the bar', () async {
      final fixture = _Fixture();

      unawaited(fixture.trackFinding(work: () => Completer<void>().future));
      await pumpEventQueue();

      expect(
        fixture.loading,
        const LoadingActive(
          count: 1,
          status: BusyStatus(activity: BusyActivity.findingMeetings),
        ),
      );
    });

    test('finished work dismisses the bar', () async {
      final fixture = _Fixture();
      final finish = Completer<void>();
      final work = fixture.trackFinding(work: () => finish.future);
      await pumpEventQueue();

      finish.complete();
      await work;
      await pumpEventQueue();

      expect(fixture.loading, const LoadingIdle());
    });

    test('a failed piece of work still ends the busy activity', () async {
      final fixture = _Fixture();

      await expectLater(
        fixture.trackFinding(
          work: () => Future.error(StateError('offline')),
        ),
        throwsStateError,
      );

      expect(fixture.busyStarted, hasLength(1));
      expect(fixture.busyEnded, hasLength(1));
    });
  });

  group('MenuController', () {
    test('starts closed', () {
      final fixture = _Fixture();

      expect(fixture.menu, NaDrawerVisibility.closed);
    });

    test('opens', () {
      final fixture = _Fixture()..openMenu();

      expect(fixture.menu, NaDrawerVisibility.open);
    });

    test('closes', () {
      final fixture = _Fixture()
        ..openMenu()
        ..closeMenu();

      expect(fixture.menu, NaDrawerVisibility.closed);
    });
  });

  group('destinations', () {
    test('twelve destinations in legacy order', () {
      expect(MenuDestination.values.map((d) => d.path.value), [
        '/home',
        '/map-search',
        '/location-search',
        '/listfull',
        '/jft',
        '/cleantime-counter',
        '/events',
        '/audiobooks',
        '/speaks',
        '/grc',
        '/settings',
        '/contact',
      ]);
    });

    test('book routes in order', () {
      expect(BookRoute.values.map((b) => b.path.value), [
        '/basic-text',
        '/how-and-why',
        '/step-working-guides',
      ]);
    });
  });

  group('docked player', () {
    test('no player takes no height', () {
      expect(const NoPlayer().height, 0);
    });

    test('a docked player takes its height', () {
      expect(
        const PlayerDocked(player: SizedBox.shrink(), height: 64).height,
        64,
      );
    });

    test('nothing docks while the player is idle', () {
      final fixture = _Fixture();

      expect(fixture.docked, isA<NoPlayer>());
    });

    test('the player docks while it is active', () async {
      final fixture = _Fixture();

      await fixture.play();

      expect(
        fixture.docked,
        isA<PlayerDocked>().having(
          (docked) => docked.height,
          'height',
          DockedPlayerBar.height,
        ),
      );
    });

    test('the player undocks when it stops', () async {
      final fixture = _Fixture();
      await fixture.play();

      await fixture.stop();

      expect(fixture.docked, isA<NoPlayer>());
    });
  });

  group('loading states', () {
    test('idle hashes by value', () {
      expect(const LoadingIdle().hashCode, const LoadingIdle().hashCode);
    });

    test('active hashes by value', () {
      expect(
        const LoadingActive(count: 1, status: LoadingText(text: 'a')).hashCode,
        const LoadingActive(count: 1, status: LoadingText(text: 'a')).hashCode,
      );
    });

    test('busy status hashes by value', () {
      expect(
        const BusyStatus(activity: BusyActivity.findingMeetings).hashCode,
        const BusyStatus(activity: BusyActivity.findingMeetings).hashCode,
      );
    });
  });
}

const NaLabel _locating = NaLabel('Locating…');
const NaLabel _finding = NaLabel('Finding meetings…');

final class _Fixture {
  factory _Fixture() {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    final subscription = harness.container.listen(
      globalLoadingProvider,
      (previous, next) {},
    );
    addTearDown(subscription.close);
    return _Fixture._(harness: harness);
  }

  const _Fixture._({required TestContainer harness}) : _harness = harness;

  final TestContainer _harness;

  LoadingActivity get loading => _harness.read(globalLoadingProvider);

  NaDrawerVisibility get menu => _harness.read(menuControllerProvider);

  DockedPlayer get docked => _harness.read(dockedPlayerProvider);

  Iterable<BusyStarted> get busyStarted =>
      _harness.events.recordedOf<BusyStarted>();

  Iterable<BusyEnded> get busyEnded => _harness.events.recordedOf<BusyEnded>();

  void present({required NaLabel text}) =>
      _harness.read(globalLoadingProvider.notifier).present(text: text.value);

  void dismiss() => _harness.read(globalLoadingProvider.notifier).dismiss();

  void openMenu() => _harness.read(menuControllerProvider.notifier).open();

  void closeMenu() => _harness.read(menuControllerProvider.notifier).close();

  Future<void> trackFinding({required Future<void> Function() work}) =>
      BusyTracker(bus: _harness.events).track(
        activity: BusyActivity.findingMeetings,
        work: work,
      );

  Future<void> play() => _harness
      .read(mediaPlayerProvider.notifier)
      .play(playlist: aBookPlaylist(), request: const ContinueListening());

  Future<void> stop() => _harness.read(mediaPlayerProvider.notifier).stop();
}
