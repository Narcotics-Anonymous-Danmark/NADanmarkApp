@Tags(['widget'])
library;

import 'package:feature_meetings/feature_meetings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

void main() {
  setUpAll(loadNaFonts);

  group('an in-person meeting', () {
    testWidgets('shows its time, name and formats', (tester) async {
      await _Fixture.open(tester: tester, meeting: _inPerson);

      expect(find.text('Mandag 19:00 - 20:30'), findsOneWidget);
      expect(find.text('Traditionerne tro'), findsOneWidget);
      expect(find.text('Åben Møde'), findsOneWidget);
      expect(find.text('Handicap venlig'), findsOneWidget);
    });

    testWidgets('shows its comment and bus lines', (tester) async {
      await _Fixture.open(tester: tester, meeting: _inPerson);

      expect(find.text('Dyr er ikke tilladt i lokalerne'), findsOneWidget);
      expect(find.text('Bus: 2A'), findsOneWidget);
    });

    testWidgets('is neither closed nor virtual', (tester) async {
      await _Fixture.open(tester: tester, meeting: _inPerson);

      expect(find.byKey(const Key('meeting-closed-1')), findsNothing);
      expect(find.byKey(const Key('meeting-virtual-1')), findsNothing);
    });

    testWidgets('matches its golden and is accessible', (tester) async {
      await _Fixture.open(tester: tester, meeting: _inPerson);

      await expectGolden(finder: goldenTarget, name: 'card_in_person');
      await expectAccessible(tester);
    });

    testWidgets('directions open Google Maps', (tester) async {
      final fixture = await _Fixture.open(tester: tester, meeting: _inPerson);

      await fixture.tap(key: const Key('meeting-directions-1'));

      expect(fixture.openedLinks.single.host, 'www.google.com');
    });
  });

  group('a hybrid meeting', () {
    testWidgets('offers directions', (tester) async {
      await _Fixture.open(tester: tester, meeting: _hybrid);

      expect(find.byKey(const Key('meeting-directions-2')), findsOneWidget);
    });

    testWidgets('opens the virtual link', (tester) async {
      final fixture = await _Fixture.open(tester: tester, meeting: _hybrid);

      await fixture.tap(key: const Key('meeting-virtual-2'));

      expect(fixture.openedLinks, [Uri.parse('https://zoom.example/j/2')]);
    });

    testWidgets('matches its golden and is accessible', (tester) async {
      await _Fixture.open(tester: tester, meeting: _hybrid);

      await expectGolden(finder: goldenTarget, name: 'card_hybrid');
      await expectAccessible(tester);
    });
  });

  group('a virtual meeting with a phone number', () {
    testWidgets('offers no directions', (tester) async {
      await _Fixture.open(tester: tester, meeting: _virtualWithPhone);

      expect(find.byKey(const Key('meeting-directions-3')), findsNothing);
    });

    testWidgets('offers the dial-in', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meeting: _virtualWithPhone,
      );

      await fixture.tap(key: const Key('meeting-dial-in-3'));

      expect(fixture.openedLinks, [
        Uri(scheme: 'tel', path: '+45 11 22 33 44'),
      ]);
    });

    testWidgets('matches its golden and is accessible', (tester) async {
      await _Fixture.open(tester: tester, meeting: _virtualWithPhone);

      await expectGolden(finder: goldenTarget, name: 'card_virtual_phone');
      await expectAccessible(tester);
    });
  });

  group('a temporarily closed meeting', () {
    testWidgets('shows the red chip', (tester) async {
      await _Fixture.open(tester: tester, meeting: _closed);

      expect(
        find.descendant(
          of: find.byKey(const Key('meeting-closed-4')),
          matching: find.text('Midlertidigt lukket'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('matches its golden and is accessible', (tester) async {
      await _Fixture.open(tester: tester, meeting: _closed);

      await expectGolden(finder: goldenTarget, name: 'card_closed');
      await expectAccessible(tester);
    });
  });

  group('format chips', () {
    testWidgets('no chips are shown while the formats are loading', (
      tester,
    ) async {
      await _Fixture.open(
        tester: tester,
        meeting: aMeeting(id: 5),
        formats: _Formats.loading,
      );

      expect(find.byKey(const Key('meeting-formats-5')), findsNothing);
    });

    testWidgets('tapping the chips opens the formats popover', (tester) async {
      final fixture = await _Fixture.open(tester: tester, meeting: _withChips);

      await fixture.tap(key: const Key('meeting-formats-6'));

      expect(_popover, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('format-row-ST')),
          matching: find.text('Stempelmøde'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('format-row-ÅM')),
          matching: find.text('ÅM'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the popover tap targets are accessible', (tester) async {
      final fixture = await _Fixture.open(tester: tester, meeting: _withChips);

      await fixture.tap(key: const Key('meeting-formats-6'));

      await expectTapTargetsAccessible(tester);
    });

    testWidgets('closing the popover hides it', (tester) async {
      final fixture = await _Fixture.open(tester: tester, meeting: _withChips);
      await fixture.tap(key: const Key('meeting-formats-6'));

      await fixture.tap(key: const Key('formats-popover-close'));

      expect(_popover, findsNothing);
    });
  });

  group('the popover body', () {
    testWidgets('shows an unknown key as its name', (tester) async {
      await _Fixture.openPopoverBody(tester: tester);

      expect(
        find.descendant(
          of: find.byKey(const Key('format-row-XYZ')),
          matching: find.text('XYZ'),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('lists key, name and description', (tester) async {
      await _Fixture.openPopoverBody(tester: tester);

      await expectGolden(finder: goldenTarget, name: 'formats_popover');
      await expectAccessible(tester);
    });
  });
}

final Meeting _inPerson = aMeeting(
  id: 1,
  weekday: Weekday.monday,
  startTime: '19:00:00',
  duration: '01:30:00',
  formats: 'ÅM,HV',
  sharedIds: '17,33',
  busLines: 'Bus Lines#@-@#2A',
);

final Meeting _hybrid = aMeeting(
  id: 2,
  formats: 'HY',
  sharedIds: '',
  virtualLink: 'https://zoom.example/j/2',
);

final Meeting _virtualWithPhone = aMeeting(
  id: 3,
  formats: 'VM',
  sharedIds: '57',
  municipality: '',
  virtualLink: 'https://zoom.example/j/3',
  phoneMeeting: '+45 11 22 33 44',
);

final Meeting _closed = aMeeting(id: 4, formats: 'TC', sharedIds: '');

final Meeting _withChips = aMeeting(
  id: 6,
  formats: 'ÅM,ST',
  sharedIds: '17,55',
);

final Finder _popover = find.byKey(const Key('formats-popover'));

enum _Formats { loaded, loading }

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required TestContainer harness,
  }) : _tester = tester,
       _harness = harness;

  final WidgetTester _tester;
  final TestContainer _harness;

  static Future<_Fixture> open({
    required WidgetTester tester,
    required Meeting meeting,
    _Formats formats = _Formats.loaded,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    switch (formats) {
      case _Formats.loaded:
        await harness.read(meetingFormatsProvider.notifier).ensureLoaded();
      case _Formats.loading:
        break;
    }
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(child: MeetingCard(meeting: meeting)),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  static Future<_Fixture> openPopoverBody({
    required WidgetTester tester,
  }) async {
    final harness = TestContainer.build();
    addTearDown(harness.dispose);
    final formats =
        FormatIndex.build(
          rows: recordedFormatRows(),
          display: FormatLanguageCode.danish,
        ).formatsOf(
          codes: const MeetingFormatCodes(
            keys: [FormatKey('ST'), FormatKey('ÅM'), FormatKey('XYZ')],
            sharedIds: [],
          ),
          origin: MeetingOrigin.denmark,
        );
    await pumpFeature(
      tester: tester,
      harness: harness,
      child: goldenFrame(
        child: SizedBox(
          height: 420,
          child: NaPopover(
            closeKey: const Key('close'),
            title: 'Mødeformater',
            closeLabel: 'Luk',
            onClose: () {},
            child: FormatsPopoverBody(
              meetingName: 'Traditionerne tro',
              formats: formats,
            ),
          ),
        ),
      ),
    );
    return _Fixture._(tester: tester, harness: harness);
  }

  List<Uri> get openedLinks => _harness.links.opened;

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }
}
