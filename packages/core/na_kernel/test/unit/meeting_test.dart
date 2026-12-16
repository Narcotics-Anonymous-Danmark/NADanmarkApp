@Tags(['unit'])
library;

import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/meetings.dart';

void main() {
  group('Meeting value semantics', () {
    test('a meeting equals an identical copy', () {
      expect(aMeeting(), aMeeting());
      expect(aMeeting().hashCode, aMeeting().hashCode);
    });

    test('a meeting differs by id', () {
      expect(aMeeting(id: 2), isNot(aMeeting()));
    });

    test('a meeting differs by location lines', () {
      expect(aMeeting(locationLines: ['Andet']), isNot(aMeeting()));
    });

    test('a meeting differs by formats', () {
      expect(aMeeting(formats: ['O']), isNot(aMeeting()));
    });

    test('a meeting describes its id, name and times', () {
      expect(
        aMeeting().toString(),
        'Meeting(1, Bare for i dag, monday 19:00 - 20:00)',
      );
    });
  });

  group('the sealed parts', () {
    test('mapped locations compare by value', () {
      expect(_mapped, const Mapped(point: _point));
    });

    test('unmapped locations compare by value', () {
      expect(const Unmapped(), const Unmapped());
    });

    test('virtual links compare by value', () {
      expect(aVirtualLink(), aVirtualLink());
    });

    test('no virtual link differs from a link', () {
      expect(const NoVirtualLink(), isNot(aVirtualLink()));
    });

    test('dial-in numbers compare by value', () {
      expect(
        const DialInNumber(number: PhoneNumber('+45 1')),
        const DialInNumber(number: PhoneNumber('+45 1')),
      );
    });

    test('comments compare by value', () {
      expect(
        const Comment(text: CommentText('x')),
        const Comment(text: CommentText('x')),
      );
    });

    test('no comment differs from a comment', () {
      expect(const NoComment(), isNot(const Comment(text: CommentText('x'))));
    });

    test('the absent parts hash apart', () {
      expect(
        {
          _mapped.hashCode,
          const Unmapped().hashCode,
          const NoDialIn().hashCode,
          const NoComment().hashCode,
          const NoVirtualLink().hashCode,
        },
        hasLength(5),
      );
    });
  });

  group('Meeting times', () {
    test('end time is start plus duration', () {
      expect(
        aMeeting(
          duration: const Duration(hours: 1, minutes: 30),
        ).times.toString(),
        '19:00 - 20:30',
      );
    });

    test('a blank duration ends when it starts', () {
      expect(
        aMeeting(duration: Duration.zero).times.toString(),
        '19:00 - 19:00',
      );
    });

    test('a meeting past midnight wraps to the next day', () {
      expect(aMeeting(hour: 23, minute: 30).times.toString(), '23:30 - 00:30');
    });
  });

  group('Temporarily closed rule', () {
    test('TC without virtual link is closed', () {
      expect(
        aMeeting(formats: ['O', 'TC']).closure,
        TemporaryClosure.temporarilyClosed,
      );
    });

    test('TC with a virtual link is not closed', () {
      expect(
        aMeeting(formats: ['O', 'TC'], virtualLink: aVirtualLink()).closure,
        TemporaryClosure.open,
      );
    });

    test('a key that only contains TC is not closed', () {
      expect(aMeeting(formats: ['O', 'ATC']).closure, TemporaryClosure.open);
    });

    test('TC matches case-insensitively', () {
      expect(
        aMeeting(formats: ['tc']).closure,
        TemporaryClosure.temporarilyClosed,
      );
    });
  });

  group('Meeting card actions', () {
    test(
      'in-person meeting opens the Google Maps search for its coordinates',
      () {
        expect(aMeeting().actions, [
          OpenDirections(
            uri: Uri.parse(
              'https://www.google.com/maps/search/'
              '?api=1&query=55.476224,8.4606976',
            ),
          ),
        ]);
      },
    );

    test('a hybrid meeting has the virtual link as venue', () {
      final meeting = aMeeting(formats: ['HY'], virtualLink: aVirtualLink());

      expect(
        meeting.venue,
        Hybrid(link: Uri.parse('https://zoom.example/j/1')),
      );
    });

    test('hybrid meeting offers directions and the virtual link', () {
      final meeting = aMeeting(formats: ['HY'], virtualLink: aVirtualLink());

      expect(meeting.actions.map((action) => action.runtimeType), [
        OpenDirections,
        JoinVirtualMeeting,
      ]);
    });

    test('a virtual meeting with a phone number is virtual', () {
      final meeting = aMeeting(
        virtualLink: aVirtualLink(),
        dialIn: const DialInNumber(number: PhoneNumber('+45 12 34')),
      );

      expect(meeting.venue, isA<Virtual>());
    });

    test(
      'virtual meeting with a phone number offers the link and the dial-in',
      () {
        final meeting = aMeeting(
          virtualLink: aVirtualLink(),
          dialIn: const DialInNumber(number: PhoneNumber('+45 12 34')),
        );

        expect(meeting.actions, [
          JoinVirtualMeeting(uri: Uri.parse('https://zoom.example/j/1')),
          CallDialIn(
            uri: Uri(scheme: 'tel', path: '+45 12 34'),
          ),
        ]);
      },
    );

    test('a dial-in number without a virtual link offers nothing extra', () {
      final meeting = aMeeting(
        dialIn: const DialInNumber(number: PhoneNumber('+45 12 34')),
      );

      expect(meeting.actions.single, isA<OpenDirections>());
    });

    test('a meeting without coordinates offers no directions', () {
      expect(aMeeting(location: const Unmapped()).actions, isEmpty);
    });

    test('HY without a virtual link is an in-person meeting', () {
      expect(aMeeting(formats: ['HY']).venue, const InPerson());
    });
  });

  group('Transit lines', () {
    test('the bus prefix is stripped', () {
      expect(
        TransitLine.fromWire(
          kind: TransitKind.bus,
          text: 'Bus Lines#@-@#2A, 5C',
        ).lines,
        '2A, 5C',
      );
    });

    test('prefixes are stripped case-insensitively everywhere', () {
      expect(
        TransitLine.fromWire(
          kind: TransitKind.train,
          text: 'train lines#@-@#S Train Lines#@-@#E',
        ).lines,
        'S  E',
      );
    });

    test('text without the BMLT separator is kept', () {
      expect(
        TransitLine.fromWire(kind: TransitKind.bus, text: 'Bus Lines 1').lines,
        'Bus Lines 1',
      );
    });
  });
}

const GeoPoint _point = GeoPoint(
  latitude: Latitude(1),
  longitude: Longitude(2),
);

const Mapped _mapped = Mapped(point: _point);
