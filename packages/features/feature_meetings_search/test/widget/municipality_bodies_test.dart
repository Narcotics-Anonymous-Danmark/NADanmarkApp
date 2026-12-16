@Tags(['widget'])
library;

import 'package:feature_meetings_search/feature_meetings_search.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('MunicipalityListBody', () {
    testWidgets('lists the municipalities', (tester) async {
      await _Fixture.open(tester: tester, body: _Body.municipalities);

      expect(find.byKey(const Key('municipality-row-Online')), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'municipalities_loaded');
      await expectAccessible(tester);
    });

    testWidgets('opens a tapped municipality', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        body: _Body.municipalities,
      );

      await fixture.tap(key: const Key('municipality-row-Varde'));

      expect(fixture.opened, [const MunicipalitySegment('Varde')]);
    });

    testWidgets('shows nothing while loading', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        body: _Body.municipalities,
        hold: _Hold.municipalities,
      );

      expect(find.byType(NaDisclosureRow), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'municipalities_loading');
      await fixture.release();
    });

    testWidgets('an empty list says nothing found', (tester) async {
      await _Fixture.open(
        tester: tester,
        body: _Body.municipalities,
        municipalities: _Municipalities.none,
      );

      expect(find.text('Intet fundet'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'municipalities_empty');
      await expectAccessible(tester);
    });

    testWidgets('a failure shows the error', (tester) async {
      await _Fixture.open(
        tester: tester,
        body: _Body.municipalities,
        municipalities: _Municipalities.failingUntilRetried,
      );

      expect(find.text('Møderne kunne ikke hentes'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'municipalities_error');
      await expectAccessible(tester);
    });

    testWidgets('a failure offers a retry that recovers', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        body: _Body.municipalities,
        municipalities: _Municipalities.failingUntilRetried,
      );

      await fixture.retry();

      expect(find.byKey(const Key('municipality-row-Aarhus')), findsOneWidget);
    });
  });

  group('MunicipalityMeetingsBody', () {
    testWidgets('lists the meetings of the municipality', (tester) async {
      await _Fixture.open(tester: tester, body: _Body.meetingsInVarde);

      expect(find.text('Søndag (1)'), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'meetings_loaded');
      await expectAccessible(tester);
    });

    testWidgets('meetings elsewhere only is nothing found', (tester) async {
      await _Fixture.open(
        tester: tester,
        body: _Body.meetingsInVarde,
        meetings: _Meetings.elsewhereOnly,
      );

      expect(find.text('Intet fundet'), findsOneWidget);
    });

    testWidgets('a failure shows the error', (tester) async {
      await _Fixture.open(
        tester: tester,
        body: _Body.meetingsInVarde,
        meetings: _Meetings.failingUntilRetried,
      );

      expect(find.text('Møderne kunne ikke hentes'), findsOneWidget);
    });

    testWidgets('a failure offers a retry that recovers', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        body: _Body.meetingsInVarde,
        meetings: _Meetings.failingUntilRetried,
      );

      await fixture.retry();

      expect(find.text('Søndag (1)'), findsOneWidget);
    });

    testWidgets('shows nothing while loading', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        body: _Body.meetingsInVarde,
        hold: _Hold.meetings,
      );

      expect(find.byType(NaSectionHeader), findsNothing);
      await fixture.release();
    });

    testWidgets('shows the meetings once loaded', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        body: _Body.meetingsInVarde,
        hold: _Hold.meetings,
      );

      await fixture.release();

      expect(find.byType(NaSectionHeader), findsOneWidget);
    });
  });

  group('MunicipalitySegment', () {
    test('the Online segment maps to the online group', () {
      expect(
        const MunicipalitySegment('Online').municipality,
        const OnlineMunicipality(),
      );
    });

    test('the online group maps back to the Online segment', () {
      expect(
        MunicipalitySegment.of(municipality: const OnlineMunicipality()),
        const MunicipalitySegment('Online'),
      );
    });

    test('a named segment maps to its municipality', () {
      expect(const MunicipalitySegment('Varde').municipality, _varde);
    });
  });
}

const NamedMunicipality _varde = NamedMunicipality(
  name: MunicipalityName('Varde'),
);

enum _Body { municipalities, meetingsInVarde }

enum _Municipalities { three, none, failingUntilRetried }

enum _Meetings { one, elsewhereOnly, failingUntilRetried }

enum _Hold { nothing, municipalities, meetings }

final class _Fixture {
  _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
    required List<PortGate> gates,
  }) : _tester = tester,
       _harness = harness,
       _gates = gates;

  static const Failure _offline = NetworkFailure(detail: 'offline');

  final WidgetTester _tester;
  final TestContainer _harness;
  final List<PortGate> _gates;
  final List<MunicipalitySegment> opened = [];

  static Future<_Fixture> open({
    required WidgetTester tester,
    required _Body body,
    _Municipalities municipalities = _Municipalities.three,
    _Meetings meetings = _Meetings.one,
    _Hold hold = _Hold.nothing,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    harness.meetingSearch
      ..municipalities = switch (municipalities) {
        _Municipalities.three => const Ok(
          value: [
            MunicipalityName('Aarhus'),
            MunicipalityName('Varde'),
            MunicipalityName(''),
          ],
        ),
        _Municipalities.none => const Ok(value: []),
        _Municipalities.failingUntilRetried => const Err(error: _offline),
      }
      ..meetings = switch (meetings) {
        _Meetings.one => Ok(value: [aMeeting(id: 1)]),
        _Meetings.elsewhereOnly => Ok(
          value: [aMeeting(municipality: 'Aarhus')],
        ),
        _Meetings.failingUntilRetried => const Err(error: _offline),
      };
    final fixture = _Fixture._(
      tester: tester,
      harness: harness,
      gates: switch (hold) {
        _Hold.nothing => const [],
        _Hold.municipalities => [harness.meetingSearch.holdMunicipalities()],
        _Hold.meetings => [harness.meetingSearch.holdMeetings()],
      },
    );
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(
        child: SizedBox(
          height: 480,
          child: ColoredBox(
            color: NaColors.light.background,
            child: switch (body) {
              _Body.municipalities => MunicipalityListBody(
                onOpen: fixture.opened.add,
              ),
              _Body.meetingsInVarde => const MunicipalityMeetingsBody(
                municipality: _varde,
                firstDay: FirstDayOfWeek.monday,
              ),
            },
          ),
        ),
      ),
    );
    return fixture;
  }

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> retry() async {
    _harness.meetingSearch
      ..municipalities = const Ok(value: [MunicipalityName('Aarhus')])
      ..meetings = Ok(value: [aMeeting(id: 1)]);
    await tap(key: const Key('meetings-retry'));
  }

  Future<void> release() async {
    for (final gate in _gates) {
      gate.open();
    }
    await _tester.pumpAndSettle();
  }
}
