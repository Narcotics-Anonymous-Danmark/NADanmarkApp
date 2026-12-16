@Tags(['acceptance'])
library;

import 'package:feature_shell/feature_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/meetings.dart';
import '../support/pump_app.dart';

void main() {
  group('Requirement: BMLT endpoints', () {
    testWidgets('Empty object means no meetings', (tester) async {
      await _Fixture.open(
        tester: tester,
        municipalities: const ['Aarhus'],
        replies: const [
          _Reply(endpoint: BmltEndpoint.meetings, reply: BmltNoResults()),
        ],
      );

      expect(pageText('Nothing found'), findsOneWidget);
      expect(pageText('The meetings could not be loaded'), findsNothing);
    });

    testWidgets('Formats are fetched in both languages', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [aBmltMeetingDto(id: 1, weekday: 2, municipality: 'Aarhus')],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish), [
        Uri.parse('$_denmark?switcher=GetFormats&lang_enum=da'),
      ]);
      expect(fixture.requestsTo(endpoint: BmltEndpoint.formatsEnglish), [
        Uri.parse('$_denmark?switcher=GetFormats&lang_enum=en'),
      ]);
    });
  });

  group('Requirement: Full meeting list by municipality', () {
    testWidgets('Municipalities are unique and Online is last', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        municipalities: const [
          'Aarhus',
          'Aarhus',
          'København',
          '',
          'Online møde',
          'Viborg.',
        ],
      );

      final tops = fixture.topsOf(
        rows: const [
          MunicipalityName('Aarhus'),
          MunicipalityName('København'),
          MunicipalityName('Online'),
        ],
      );

      expect(tops, List.of(tops)..sort());
      expect(
        find.byKey(const Key('municipality-row-Online møde')),
        findsNothing,
      );
      expect(find.byKey(const Key('municipality-row-Viborg.')), findsNothing);
      expect(pageText('Meetings'), findsOneWidget);
    });

    testWidgets('Municipality meetings are filtered', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        municipalities: const ['Aarhus', 'København'],
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 2, municipality: 'Aarhus'),
          aBmltMeetingDto(id: 2, weekday: 2, municipality: 'København'),
        ],
      );

      await fixture.visit(municipality: _aarhus);
      expect(pageText('Aarhus'), findsWidgets);
      expect(find.byKey(const Key('back-button')), findsOneWidget);
      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
      await fixture.openDay(day: Weekday.monday);

      expect(_Fixture.cardOf(id: const MeetingId(1)), findsOneWidget);
      expect(_Fixture.cardOf(id: const MeetingId(2)), findsNothing);
    });

    testWidgets('Online groups all blank-like municipalities', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        municipalities: const ['Aarhus', ''],
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 2, municipality: ''),
          aBmltMeetingDto(id: 2, weekday: 2, municipality: 'Online møde'),
          aBmltMeetingDto(id: 3, weekday: 2, municipality: 'Viborg online'),
          aBmltMeetingDto(id: 4, weekday: 2, municipality: 'Viborg.'),
          aBmltMeetingDto(id: 5, weekday: 2, municipality: 'Aarhus'),
        ],
      );

      await fixture.visit(municipality: const MunicipalityName('Online'));
      expect(fixture.label(day: Weekday.monday), 'Monday (4)');
      await fixture.openDay(day: Weekday.monday);

      expect(
        const [
          MeetingId(1),
          MeetingId(2),
          MeetingId(3),
          MeetingId(4),
        ].map((id) => _Fixture.cardOf(id: id).evaluate().length),
        [1, 1, 1, 1],
      );
      expect(_Fixture.cardOf(id: const MeetingId(5)), findsNothing);
    });

    testWidgets('Back returns to the municipality list', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        municipalities: const ['Aarhus'],
        meetings: [aBmltMeetingDto(id: 1, weekday: 2, municipality: 'Aarhus')],
      );

      await fixture.visit(municipality: _aarhus);
      await fixture.goBack();

      expect(pageText('Meetings'), findsOneWidget);
      expect(find.byKey(const Key('municipality-row-Aarhus')), findsOneWidget);
    });

    testWidgets('No municipalities', (tester) async {
      await _Fixture.open(
        tester: tester,
        location: _listPage,
        replies: const [
          _Reply(
            endpoint: BmltEndpoint.municipalities,
            reply: BmltNoResults(),
          ),
        ],
      );

      expect(pageText('Nothing found'), findsOneWidget);
      expect(_Fixture.loadingBar, findsNothing);
    });

    testWidgets('Failed request can be retried', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        replies: const [
          _Reply(
            endpoint: BmltEndpoint.municipalities,
            reply: BmltUnreachable(),
          ),
        ],
      );
      expect(pageText('The meetings could not be loaded'), findsOneWidget);
      expect(_Fixture.loadingBar, findsNothing);
      fixture.serve(
        reply: _Reply(
          endpoint: BmltEndpoint.municipalities,
          reply: BmltRows.municipalities(
            municipalities: [aBmltMunicipalityDto(municipality: 'Aarhus')],
          ),
        ),
      );

      await fixture.tap(key: const Key('meetings-retry'));

      expect(pageText('The meetings could not be loaded'), findsNothing);
      expect(find.byKey(const Key('municipality-row-Aarhus')), findsOneWidget);
      expect(_Fixture.loadingBar, findsNothing);
    });

    testWidgets('Previous municipality is not shown while loading', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        municipalities: const ['Aarhus', 'København'],
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 2, municipality: 'Aarhus'),
          aBmltMeetingDto(id: 2, weekday: 3, municipality: 'København'),
        ],
      );
      await fixture.visit(municipality: _aarhus);
      expect(_Fixture.section(day: Weekday.monday), findsOneWidget);
      await fixture.goBack();
      final held = fixture.hold(endpoint: BmltEndpoint.meetings);

      await fixture.startOpening(
        municipality: const MunicipalityName('København'),
      );
      expect(_Fixture.section(day: Weekday.monday), findsNothing);
      expect(_Fixture.cardOf(id: const MeetingId(1)), findsNothing);
      held.release();
      await tester.pumpAndSettle();

      expect(_Fixture.section(day: Weekday.tuesday), findsOneWidget);
    });
  });

  group('Requirement: Weekday grouping and ordering', () {
    testWidgets('Monday first moves Sunday to the end', (tester) async {
      await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 1, municipality: 'Aarhus'),
          aBmltMeetingDto(id: 2, weekday: 2, municipality: 'Aarhus'),
        ],
      );

      expect(
        tester.getTopLeft(_Fixture.section(day: Weekday.monday)).dy,
        lessThan(tester.getTopLeft(_Fixture.section(day: Weekday.sunday)).dy),
      );
    });

    testWidgets("Today's header is highlighted", (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        today: _Today.wednesday,
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 3, municipality: 'Aarhus'),
          aBmltMeetingDto(id: 2, weekday: 4, municipality: 'Aarhus'),
        ],
      );

      expect(fixture.label(day: Weekday.wednesday), 'Wednesday (1)');
      expect(
        fixture.colourOf(day: Weekday.wednesday),
        NaColors.light.secondary,
      );
      expect(fixture.colourOf(day: Weekday.tuesday), NaColors.light.primary);
    });

    testWidgets('One section open at a time', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(id: 1, weekday: 2, municipality: 'Aarhus'),
          aBmltMeetingDto(id: 2, weekday: 3, municipality: 'Aarhus'),
        ],
      );
      expect(_Fixture.cardOf(id: const MeetingId(1)), findsNothing);

      await fixture.openDay(day: Weekday.monday);
      expect(_Fixture.cardOf(id: const MeetingId(1)), findsOneWidget);
      await fixture.openDay(day: Weekday.tuesday);

      expect(_Fixture.cardOf(id: const MeetingId(2)), findsOneWidget);
      expect(_Fixture.cardOf(id: const MeetingId(1)), findsNothing);
    });
  });

  group('Requirement: Day and hour filters', () {
    testWidgets('Day filter keeps one section', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: _Fixture.fridayAndMonday(),
      );
      expect(fixture.dayFilter, 'All days');

      await fixture.chooseDays(toggle: const [Weekday.friday]);

      expect(fixture.label(day: Weekday.friday), 'Friday (3)');
      expect(_Fixture.section(day: Weekday.monday), findsNothing);
    });

    testWidgets('Several days can be selected', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          ..._Fixture.fridayAndMonday(),
          aBmltMeetingDto(id: 9, weekday: 4, municipality: 'Aarhus'),
        ],
      );

      await fixture.chooseDays(toggle: const [Weekday.monday, Weekday.friday]);

      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
      expect(fixture.label(day: Weekday.friday), 'Friday (3)');
      expect(_Fixture.section(day: Weekday.wednesday), findsNothing);
      expect(fixture.dayFilter, 'Monday, Friday');
    });

    testWidgets('Unchecking every day shows all days', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: _Fixture.fridayAndMonday(),
      );

      await fixture.chooseDays(toggle: const [Weekday.friday]);
      await fixture.chooseDays(toggle: const [Weekday.friday]);

      expect(_Fixture.section(day: Weekday.monday), findsOneWidget);
      expect(_Fixture.section(day: Weekday.friday), findsOneWidget);
      expect(fixture.dayFilter, 'All days');
    });

    testWidgets('Cancel keeps the selected days', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: _Fixture.fridayAndMonday(),
      );

      await fixture.chooseDays(toggle: const [Weekday.friday]);
      await fixture.chooseDays(
        toggle: const [Weekday.monday],
        answer: SheetAnswer.cancel,
      );

      expect(_Fixture.section(day: Weekday.monday), findsNothing);
      expect(fixture.label(day: Weekday.friday), 'Friday (3)');
      expect(fixture.dayFilter, 'Friday');
    });

    testWidgets('Hour range shows its hours', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: _Fixture.fridayAndMonday(),
      );
      expect(fixture.hourRange, '00:00 – 23:59');

      await fixture.narrowHoursToEvening();

      expect(fixture.hourRange, '18:00 – 20:59');
    });

    testWidgets('Hour range filters by start hour', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: _Fixture.fridayAndMonday(),
      );

      await fixture.narrowHoursToEvening();
      await fixture.wait(by: const Duration(milliseconds: 350));
      expect(fixture.label(day: Weekday.friday), 'Friday (2)');
      expect(fixture.label(day: Weekday.monday), 'Monday (1)');
      await fixture.openDay(day: Weekday.friday);

      expect(_Fixture.cardOf(id: const MeetingId(1)), findsNothing);
      expect(_Fixture.cardOf(id: const MeetingId(2)), findsOneWidget);
      expect(_Fixture.cardOf(id: const MeetingId(3)), findsOneWidget);
    });
  });

  group('Requirement: Meeting times', () {
    testWidgets('End time is start plus duration', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            startTime: '19:00:00',
            duration: '01:30:00',
            municipality: 'Aarhus',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(
        tester.widget<Text>(find.byKey(const Key('meeting-badge-1'))).data,
        'Monday 19:00 - 20:30',
      );
    });
  });

  group('Requirement: Meeting card', () {
    testWidgets('Only present fields are rendered', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            locationText: '',
            street: 'Gade 1',
            postalCode: '',
            comments: '',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.location, ['Gade 1', 'Aarhus']);
    });

    testWidgets('Transit prefix is stripped', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            busLines: 'Bus Lines#@-@#2A, 5C',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(inCard(1, find.text('Bus: 2A, 5C')), findsOneWidget);
    });

    testWidgets('Postal code is shown', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            postalCode: '8000',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.location, contains('8000'));
    });
  });

  group('Requirement: Temporarily closed rule', () {
    testWidgets('TC without virtual link is closed', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'O,TC',
            sharedIds: '',
            virtualLink: '',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(
        tester
            .widget<Text>(
              find.descendant(of: _Fixture.closed, matching: find.byType(Text)),
            )
            .data,
        'Temporarily closed',
      );
    });

    testWidgets('TC with a virtual link is not closed', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'O,TC',
            sharedIds: '',
            virtualLink: 'https://zoom.example/j/1',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(_Fixture.closed, findsNothing);
    });

    testWidgets('A key that only contains TC is not closed', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'O,ATC',
            sharedIds: '',
            virtualLink: '',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(_Fixture.closed, findsNothing);
    });
  });

  group('Requirement: Meeting card actions', () {
    testWidgets('In-person meeting shows directions only', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [_Fixture.locatedMeeting()],
      );
      await fixture.openDay(day: Weekday.monday);
      expect(find.byKey(const Key('meeting-virtual-1')), findsNothing);
      expect(find.byKey(const Key('meeting-dial-in-1')), findsNothing);

      await fixture.tap(key: const Key('meeting-directions-1'));

      expect(fixture.openedLinks, [
        Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=56.15,10.2',
        ),
      ]);
    });

    testWidgets('Hybrid meeting shows directions and virtual link', (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          _Fixture.locatedMeeting(
            formats: 'HY',
            virtualLink: 'https://zoom.example/j/1',
          ),
        ],
      );
      await fixture.openDay(day: Weekday.monday);
      expect(find.byKey(const Key('meeting-directions-1')), findsOneWidget);

      await fixture.tap(key: const Key('meeting-virtual-1'));

      expect(fixture.openedLinks, [Uri.parse('https://zoom.example/j/1')]);
    });

    testWidgets('Virtual meeting with phone number', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          _Fixture.locatedMeeting(
            virtualLink: 'https://zoom.example/j/1',
            phoneMeeting: '+45 11 22 33 44',
          ),
        ],
      );
      await fixture.openDay(day: Weekday.monday);
      expect(find.byKey(const Key('meeting-directions-1')), findsNothing);
      expect(find.byKey(const Key('meeting-virtual-1')), findsOneWidget);

      await fixture.tap(key: const Key('meeting-dial-in-1'));

      expect(fixture.openedLinks, [
        Uri(scheme: 'tel', path: '+45 11 22 33 44'),
      ]);
    });
  });

  group('Requirement: Format definitions and cache', () {
    testWidgets('Fresh cache avoids the network', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [_Fixture.openMeeting()],
        stored: {
          ...inEnglish,
          'meetingFormatsCache': formatsCache(fetchedAt: anInstant(day: 7)),
        },
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Open']);
      expect(fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish), isEmpty);
      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsEnglish),
        isEmpty,
      );
    });

    testWidgets('Stale cache used when offline', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [_Fixture.openMeeting()],
        replies: _formatsOffline,
        stored: {
          ...inEnglish,
          'meetingFormatsCache': formatsCache(fetchedAt: anInstant(day: 2)),
        },
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Open']);
      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish),
        isNotEmpty,
      );
    });

    testWidgets('Failure allows retry after a minute', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: _listPage,
        municipalities: const ['Aarhus'],
        meetings: [_Fixture.openMeeting()],
        replies: _formatsOffline,
      );

      await fixture.openAarhusOnMonday();
      expect(fixture.chips, ['ÅM']);
      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish),
        hasLength(1),
      );
      await fixture.goBack();
      await fixture.openAarhusOnMonday();
      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish),
        hasLength(1),
      );
      fixture.serveRecordedFormatsAfter(by: const Duration(seconds: 61));
      await fixture.goBack();
      await fixture.openAarhusOnMonday();

      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish),
        hasLength(2),
      );
      expect(fixture.chips, ['Open']);
    });

    testWidgets('Concurrent meetings share one fetch', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: List.generate(
          20,
          (index) => aBmltMeetingDto(
            id: index + 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'ÅM',
            sharedIds: '17',
          ),
        ),
      );

      await fixture.openDay(day: Weekday.monday);

      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsDanish),
        hasLength(1),
      );
      expect(
        fixture.requestsTo(endpoint: BmltEndpoint.formatsEnglish),
        hasLength(1),
      );
    });
  });

  group('Requirement: Format category and display language', () {
    testWidgets('Danish names in Danish', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {},
        meetings: [_Fixture.openMeeting()],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Åben Møde']);
    });

    testWidgets('English names in English', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [_Fixture.openMeeting()],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Open']);
    });

    testWidgets('Category mapping', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'HV',
            sharedIds: '33',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Wheelchair']);
      expect(fixture.colourOfChip(key: const FormatKey('WC')), darkChipColour);
    });
  });

  group("Requirement: Resolving a meeting's formats", () {
    testWidgets('Danish meeting resolves by shared id', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {},
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'O,TC',
            sharedIds: '17,54',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Åben Møde', 'Ingen Dyr']);
    });

    testWidgets('Unknown key is shown raw', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'XYZ',
            sharedIds: '',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['XYZ']);
      expect(
        fixture.colourOfChip(key: const FormatKey('XYZ')),
        darkChipColour,
      );
    });

    testWidgets("Formats in one category keep the meeting's order", (
      tester,
    ) async {
      final fixture = await _Fixture.open(
        tester: tester,
        stored: const {},
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'T,TR,LI',
            sharedIds: '',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Trin', 'Tradition', 'Litteratur']);
    });

    testWidgets('Ambiguous lower-case key is not guessed', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'se',
            sharedIds: '',
          ),
        ],
        replies: [
          _Reply(
            endpoint: BmltEndpoint.formatsDanish,
            reply: BmltRows.formats(
              formats: [
                aBmltFormatDto(id: 90, key: 'Se', name: 'Seniorer'),
                aBmltFormatDto(id: 91, key: 'SE', name: 'Svensk'),
              ],
            ),
          ),
          const _Reply(
            endpoint: BmltEndpoint.formatsEnglish,
            reply: BmltRows(rows: []),
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['se']);
    });
  });

  group('Requirement: Formats popover', () {
    testWidgets('Popover lists formats with descriptions', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            name: 'Håb i Aarhus',
            municipality: 'Aarhus',
            formats: 'O,TC',
            sharedIds: '',
            rootServerUri: 'https://tomato.example/main_server',
          ),
        ],
        replies: [
          _Reply(
            endpoint: BmltEndpoint.formatsEnglish,
            reply: BmltRows.formats(
              formats: [
                ...recordedEnglishFormatDtos(),
                aBmltFormatDto(
                  id: 99,
                  key: 'TC',
                  name: 'Temporarily Closed',
                  description: 'This meeting is closed for now.',
                  typeEnum: 'ALERT',
                  language: 'en',
                ),
              ],
            ),
          ),
        ],
      );
      await fixture.openDay(day: Weekday.monday);

      await openFormats(tester, 1);
      expect(inPopover(find.text('Meeting formats')), findsOneWidget);
      expect(inPopover(find.text('Håb i Aarhus')), findsOneWidget);
      expect(fixture.formatRow(key: const FormatKey('TC')), [
        'TC',
        'Temporarily Closed',
        'This meeting is closed for now.',
      ]);
      expect(fixture.formatRow(key: const FormatKey('O')), [
        'O',
        'Open',
        _openDescription,
      ]);
      await fixture.tap(key: const Key('formats-popover-close'));

      expect(find.byKey(const Key('formats-popover')), findsNothing);
    });
  });

  group('Requirement: Loading states', () {
    testWidgets('Loader text while searching', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        location: const RoutePath('/home'),
        municipalities: const ['Aarhus'],
        held: const [BmltEndpoint.municipalities],
      );

      await fixture.startOpeningMeetingsFromMenu();
      expect(fixture.loadingStatus, 'Finding meetings…');
      await fixture.releaseHeld();

      expect(_Fixture.loadingBar, findsNothing);
    });
  });

  group('Requirement: Content that stays Danish (localisation)', () {
    testWidgets('Formats follow the UI language', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'BFID',
            sharedIds: '14',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Just for Today']);
    });

    testWidgets('Danish-only format in English', (tester) async {
      final fixture = await _Fixture.open(
        tester: tester,
        meetings: [
          aBmltMeetingDto(
            id: 1,
            weekday: 2,
            municipality: 'Aarhus',
            formats: 'ST',
            sharedIds: '55',
          ),
        ],
      );

      await fixture.openDay(day: Weekday.monday);

      expect(fixture.chips, ['Stempelmøde']);
    });
  });
}

const String _denmark =
    'https://denmark.test/main_server/client_interface/json/';

const String _openDescription =
    'This meeting is open to addicts and non-addicts alike. All are welcome.';

const RoutePath _listPage = RoutePath('/listfull');

const MunicipalityName _aarhus = MunicipalityName('Aarhus');

const List<_Reply> _formatsOffline = [
  _Reply(endpoint: BmltEndpoint.formatsDanish, reply: BmltUnreachable()),
  _Reply(endpoint: BmltEndpoint.formatsEnglish, reply: BmltUnreachable()),
];

enum _Today { usual, wednesday }

final class _Reply {
  const _Reply({required this.endpoint, required this.reply});

  final BmltEndpoint endpoint;
  final BmltReply reply;
}

final class _Fixture {
  const _Fixture._({
    required WidgetTester tester,
    required AppHarness app,
    required BmltServerMimic bmlt,
    required List<BmltHeld> held,
  }) : _tester = tester,
       _app = app,
       _bmlt = bmlt,
       _held = held;

  final WidgetTester _tester;
  final AppHarness _app;
  final BmltServerMimic _bmlt;
  final List<BmltHeld> _held;

  static Future<_Fixture> open({
    required WidgetTester tester,
    RoutePath location = const RoutePath('/listfull/Aarhus'),
    List<BmltMeetingDto> meetings = const [],
    List<String> municipalities = const [],
    List<_Reply> replies = const [],
    List<BmltEndpoint> held = const [],
    Map<String, String> stored = inEnglish,
    _Today today = _Today.usual,
  }) async {
    final bmlt = bmltServing(
      meetings: meetings,
      municipalities: municipalities,
    );
    for (final reply in replies) {
      bmlt.serve(endpoint: reply.endpoint, reply: reply.reply);
    }
    final holds = List<BmltHeld>.unmodifiable(
      held.map((endpoint) => bmlt.hold(endpoint: endpoint)),
    );
    final app = await pumpMeetings(
      tester: tester,
      bmlt: bmlt,
      location: location.value,
      storedValues: stored,
      time: switch (today) {
        _Today.usual => TestTime.copenhagen(startAt: anInstant()),
        _Today.wednesday => TestTime.copenhagen(startAt: anInstant(day: 9)),
      },
    );
    addTearDown(app.dispose);
    return _Fixture._(tester: tester, app: app, bmlt: bmlt, held: holds);
  }

  static Finder get loadingBar => find.byKey(const Key('global-loading-bar'));

  static Finder get closed => find.byKey(const Key('meeting-closed-1'));

  static Finder section({required Weekday day}) => sectionHeader(day.name);

  static Finder cardOf({required MeetingId id}) => card(id.value);

  static List<BmltMeetingDto> fridayAndMonday() => [
    aBmltMeetingDto(
      id: 1,
      weekday: 6,
      startTime: '17:30:00',
      municipality: 'Aarhus',
    ),
    aBmltMeetingDto(
      id: 2,
      weekday: 6,
      startTime: '18:00:00',
      municipality: 'Aarhus',
    ),
    aBmltMeetingDto(
      id: 3,
      weekday: 6,
      startTime: '20:59:00',
      municipality: 'Aarhus',
    ),
    aBmltMeetingDto(
      id: 4,
      weekday: 2,
      startTime: '19:00:00',
      municipality: 'Aarhus',
    ),
  ];

  static BmltMeetingDto openMeeting() => aBmltMeetingDto(
    id: 1,
    weekday: 2,
    municipality: 'Aarhus',
    formats: 'ÅM',
    sharedIds: '17',
  );

  static BmltMeetingDto locatedMeeting({
    String formats = 'BT',
    String virtualLink = '',
    String phoneMeeting = '',
  }) => aBmltMeetingDto(
    id: 1,
    weekday: 2,
    municipality: 'Aarhus',
    formats: formats,
    sharedIds: '',
    virtualLink: virtualLink,
    phoneMeeting: phoneMeeting,
    latitude: '56.15',
    longitude: '10.2',
  );

  List<String> get chips => chipLabels(_tester, 1);

  List<String> get location =>
      textsIn(_tester, find.byKey(const Key('meeting-location-1')));

  List<Uri> get openedLinks => _app.links.opened;

  String get dayFilter => dayFilterValue(_tester);

  String get hourRange => hourRangeLabel(_tester);

  String get loadingStatus =>
      _tester.widget<NaIndeterminateBar>(_Fixture.loadingBar).statusText;

  List<Uri> requestsTo({required BmltEndpoint endpoint}) =>
      _bmlt.requestsTo(endpoint: endpoint);

  String label({required Weekday day}) => sectionLabel(_tester, day.name);

  Color colourOf({required Weekday day}) => sectionColour(_tester, day.name);

  Color colourOfChip({required FormatKey key}) =>
      chipColour(_tester, key.value);

  List<String> formatRow({required FormatKey key}) =>
      textsIn(_tester, find.byKey(Key('format-row-${key.value}')));

  List<double> topsOf({required List<MunicipalityName> rows}) =>
      List.unmodifiable(
        rows.map(
          (name) => _tester
              .getTopLeft(find.byKey(Key('municipality-row-${name.value}')))
              .dy,
        ),
      );

  BmltHeld hold({required BmltEndpoint endpoint}) =>
      _bmlt.hold(endpoint: endpoint);

  void serve({required _Reply reply}) =>
      _bmlt.serve(endpoint: reply.endpoint, reply: reply.reply);

  void serveRecordedFormatsAfter({required Duration by}) {
    advance(by: by);
    _bmlt
      ..serve(
        endpoint: BmltEndpoint.formatsDanish,
        reply: BmltRows.formats(formats: recordedDanishFormatDtos()),
      )
      ..serve(
        endpoint: BmltEndpoint.formatsEnglish,
        reply: BmltRows.formats(formats: recordedEnglishFormatDtos()),
      );
  }

  void advance({required Duration by}) => _app.container.time.advance(by: by);

  Future<void> releaseHeld() async {
    for (final gate in _held) {
      gate.release();
    }
    await _tester.pumpAndSettle();
  }

  Future<void> wait({required Duration by}) async {
    advance(by: by);
    await _tester.pumpAndSettle();
  }

  Future<void> tap({required Key key}) async {
    await _tester.tap(find.byKey(key));
    await _tester.pumpAndSettle();
  }

  Future<void> goBack() => tap(key: const Key('back-button'));

  Future<void> openDay({required Weekday day}) => toggleDay(_tester, day.name);

  Future<void> visit({required MunicipalityName municipality}) =>
      openMunicipality(_tester, municipality.value);

  Future<void> openAarhusOnMonday() async {
    await visit(municipality: _aarhus);
    await openDay(day: Weekday.monday);
  }

  Future<void> startOpening({required MunicipalityName municipality}) async {
    await _tester.tap(
      find.byKey(Key('municipality-row-${municipality.value}')),
    );
    await _tester.pump();
    await _tester.pump();
  }

  Future<void> chooseDays({
    required List<Weekday> toggle,
    SheetAnswer answer = SheetAnswer.confirm,
  }) => pickDays(tester: _tester, toggle: toggle, answer: answer);

  Future<void> narrowHoursToEvening() async {
    await nudgeThumb(
      tester: _tester,
      label: 'Earliest start hour',
      direction: NudgeDirection.up,
      times: 18,
    );
    await nudgeThumb(
      tester: _tester,
      label: 'Latest start hour',
      direction: NudgeDirection.down,
      times: 3,
    );
  }

  Future<void> startOpeningMeetingsFromMenu() async {
    await openMenu(_tester);
    await _tester.tap(find.byKey(const Key('menu-meetings')));
    await _tester.pump();
    await _tester.pump(const Duration(milliseconds: 300));
  }
}
