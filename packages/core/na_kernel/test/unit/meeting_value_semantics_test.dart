@Tags(['unit'])
library;

import 'package:na_kernel/boundary.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:test/test.dart';

import '../support/meetings.dart';

void main() {
  group('MeetingVenue', () {
    test('equals a venue of the same kind', () {
      expect(const InPerson(), const InPerson());
      expect(const InPerson().hashCode, const InPerson().hashCode);
      expect(Virtual(link: _link), Virtual(link: _link));
      expect(Virtual(link: _link).hashCode, Virtual(link: _link).hashCode);
      expect(Hybrid(link: _link), Hybrid(link: _link));
      expect(Hybrid(link: _link).hashCode, Hybrid(link: _link).hashCode);
    });

    test('differs by kind', () {
      expect(const InPerson(), isNot(Virtual(link: _link)));
      expect(Virtual(link: _link), isNot(Hybrid(link: _link)));
      expect(Hybrid(link: _link), isNot(const InPerson()));
    });

    test('describes itself', () {
      expect(const InPerson().toString(), isNotEmpty);
      expect(Virtual(link: _link).toString(), isNotEmpty);
      expect(Hybrid(link: _link).toString(), isNotEmpty);
    });
  });

  group('MeetingAction', () {
    test('equals an action of the same kind and target', () {
      expect(OpenDirections(uri: _link), OpenDirections(uri: _link));
      expect(
        OpenDirections(uri: _link).hashCode,
        OpenDirections(uri: _link).hashCode,
      );
      expect(JoinVirtualMeeting(uri: _link), JoinVirtualMeeting(uri: _link));
      expect(
        JoinVirtualMeeting(uri: _link).hashCode,
        JoinVirtualMeeting(uri: _link).hashCode,
      );
      expect(CallDialIn(uri: _link), CallDialIn(uri: _link));
      expect(CallDialIn(uri: _link).hashCode, CallDialIn(uri: _link).hashCode);
    });

    test('differs by kind', () {
      expect(OpenDirections(uri: _link), isNot(JoinVirtualMeeting(uri: _link)));
      expect(JoinVirtualMeeting(uri: _link), isNot(CallDialIn(uri: _link)));
      expect(CallDialIn(uri: _link), isNot(OpenDirections(uri: _link)));
    });

    test('describes itself', () {
      expect(OpenDirections(uri: _link).toString(), isNotEmpty);
      expect(JoinVirtualMeeting(uri: _link).toString(), isNotEmpty);
      expect(CallDialIn(uri: _link).toString(), isNotEmpty);
    });
  });

  group('MeetingTimes', () {
    test('equals the times of an equal meeting', () {
      expect(aMeeting().times, aMeeting().times);
      expect(aMeeting().times.hashCode, aMeeting().times.hashCode);
    });

    test('differs by hour', () {
      expect(aMeeting().times, isNot(aMeeting(hour: 7).times));
    });

    test('describes itself', () {
      expect(aMeeting().times.toString(), isNotEmpty);
    });
  });

  group('MeetingLocation', () {
    test('equals a location of the same kind', () {
      expect(_mapped, _mapped);
      expect(_mapped.hashCode, _mapped.hashCode);
      expect(const Unmapped(), const Unmapped());
      expect(const Unmapped().hashCode, const Unmapped().hashCode);
    });

    test('differs between mapped and unmapped', () {
      expect(_mapped, isNot(const Unmapped()));
      expect(const Unmapped(), isNot(_mapped));
    });

    test('describes itself', () {
      expect(_mapped.toString(), isNotEmpty);
      expect(const Unmapped().toString(), isNotEmpty);
    });
  });

  group('VirtualLink', () {
    test('equals a link of the same kind and address', () {
      expect(VirtualLinkAt(uri: _link), VirtualLinkAt(uri: _link));
      expect(
        VirtualLinkAt(uri: _link).hashCode,
        VirtualLinkAt(uri: _link).hashCode,
      );
      expect(const NoVirtualLink(), const NoVirtualLink());
      expect(const NoVirtualLink().hashCode, const NoVirtualLink().hashCode);
    });

    test('differs between present and absent', () {
      expect(VirtualLinkAt(uri: _link), isNot(const NoVirtualLink()));
      expect(const NoVirtualLink(), isNot(VirtualLinkAt(uri: _link)));
    });

    test('describes itself', () {
      expect(VirtualLinkAt(uri: _link).toString(), isNotEmpty);
      expect(const NoVirtualLink().toString(), isNotEmpty);
    });
  });

  group('DialIn', () {
    test('equals a dial-in of the same kind and number', () {
      expect(_dialIn, _dialIn);
      expect(_dialIn.hashCode, _dialIn.hashCode);
      expect(const NoDialIn(), const NoDialIn());
      expect(const NoDialIn().hashCode, const NoDialIn().hashCode);
    });

    test('differs between present and absent', () {
      expect(_dialIn, isNot(const NoDialIn()));
      expect(const NoDialIn(), isNot(_dialIn));
    });

    test('describes itself', () {
      expect(_dialIn.toString(), isNotEmpty);
      expect(const NoDialIn().toString(), isNotEmpty);
    });
  });

  group('MeetingComment', () {
    test('equals a comment of the same kind and text', () {
      expect(_comment, _comment);
      expect(_comment.hashCode, _comment.hashCode);
      expect(const NoComment(), const NoComment());
      expect(const NoComment().hashCode, const NoComment().hashCode);
    });

    test('differs between present and absent', () {
      expect(_comment, isNot(const NoComment()));
      expect(const NoComment(), isNot(_comment));
    });

    test('describes itself', () {
      expect(_comment.toString(), isNotEmpty);
      expect(const NoComment().toString(), isNotEmpty);
    });
  });

  group('TransitLine', () {
    test('equals a line of the same kind and numbers', () {
      expect(
        _busFive,
        const TransitLine(
          kind: TransitKind.bus,
          lines: TransitLines('5'),
        ),
      );
      expect(_busFive.hashCode, _busFive.hashCode);
    });

    test('differs by kind', () {
      expect(
        _busFive,
        isNot(
          const TransitLine(
            kind: TransitKind.train,
            lines: TransitLines('5'),
          ),
        ),
      );
    });

    test('describes itself', () {
      expect(_busFive.toString(), isNotEmpty);
    });
  });

  group('MeetingFormatCodes', () {
    test('equals codes with the same keys', () {
      expect(_codesO, _codesO);
      expect(_codesO.hashCode, _codesO.hashCode);
    });

    test('differs from no codes', () {
      expect(_codesO, isNot(MeetingFormatCodes.none));
    });

    test('describes itself', () {
      expect(_codesO.toString(), isNotEmpty);
    });
  });

  group('Municipality', () {
    test('equals a municipality of the same kind and name', () {
      expect(_aarhus, _aarhus);
      expect(_aarhus.hashCode, _aarhus.hashCode);
      expect(const OnlineMunicipality(), const OnlineMunicipality());
      expect(
        const OnlineMunicipality().hashCode,
        const OnlineMunicipality().hashCode,
      );
    });

    test('differs between named and online', () {
      expect(_aarhus, isNot(const OnlineMunicipality()));
      expect(const OnlineMunicipality(), isNot(_aarhus));
    });

    test('describes itself', () {
      expect(_aarhus.toString(), isNotEmpty);
      expect(const OnlineMunicipality().toString(), isNotEmpty);
    });
  });

  group('DaySection', () {
    test('equals a section of the same weekday and meetings', () {
      expect(_mondaySection(), _mondaySection());
      expect(_mondaySection().hashCode, _mondaySection().hashCode);
    });

    test('differs by weekday', () {
      expect(
        _mondaySection(),
        isNot(DaySection(weekday: Weekday.friday, meetings: [aMeeting()])),
      );
    });

    test('describes itself', () {
      expect(_mondaySection().toString(), isNotEmpty);
    });
  });

  group('DayFilter', () {
    test('equals a filter of the same weekdays', () {
      expect(const AllDays(), const AllDays());
      expect(const AllDays().hashCode, const AllDays().hashCode);
      expect(_friday(), _friday());
      expect(_friday().hashCode, _friday().hashCode);
      expect(_fridayAndMonday(), _fridayAndMonday());
      expect(_fridayAndMonday().hashCode, _fridayAndMonday().hashCode);
    });

    test('ignores the order of its weekdays', () {
      expect(
        DayFilter.of(weekdays: const {Weekday.friday, Weekday.monday}),
        DayFilter.of(weekdays: const {Weekday.monday, Weekday.friday}),
      );
    });

    test('differs by weekdays', () {
      expect(const AllDays(), isNot(_friday()));
      expect(_friday(), isNot(const AllDays()));
      expect(_fridayAndMonday(), isNot(_friday()));
    });

    test('describes itself', () {
      expect(const AllDays().toString(), isNotEmpty);
      expect(_friday().toString(), isNotEmpty);
      expect(_fridayAndMonday().toString(), isNotEmpty);
    });
  });

  group('HourRange', () {
    test('equals a range of the same bounds', () {
      expect(_oneToTwo, _oneToTwo);
      expect(_oneToTwo.hashCode, _oneToTwo.hashCode);
    });

    test('differs from the whole day', () {
      expect(_oneToTwo, isNot(HourRange.wholeDay));
    });

    test('describes itself', () {
      expect(_oneToTwo.toString(), isNotEmpty);
    });
  });

  group('FormatDescription', () {
    test('equals a description of the same kind and text', () {
      expect(_described, _described);
      expect(_described.hashCode, _described.hashCode);
      expect(const NoDescription(), const NoDescription());
      expect(const NoDescription().hashCode, const NoDescription().hashCode);
    });

    test('differs between present and absent', () {
      expect(_described, isNot(const NoDescription()));
      expect(const NoDescription(), isNot(_described));
    });

    test('describes itself', () {
      expect(_described.toString(), isNotEmpty);
      expect(const NoDescription().toString(), isNotEmpty);
    });
  });

  group('MeetingFormat', () {
    test('equals a format built from the same row', () {
      expect(
        MeetingFormat.fromRow(row: aFormatRow()),
        MeetingFormat.fromRow(row: aFormatRow()),
      );
      expect(
        MeetingFormat.fromRow(row: aFormatRow()).hashCode,
        MeetingFormat.fromRow(row: aFormatRow()).hashCode,
      );
    });

    test('differs by key', () {
      expect(
        MeetingFormat.fromRow(row: aFormatRow()),
        isNot(MeetingFormat.fromRow(row: aFormatRow(key: 'X'))),
      );
    });

    test('describes itself', () {
      expect(
        MeetingFormat.fromRow(row: aFormatRow()).toString(),
        isNotEmpty,
      );
    });
  });

  group('FormatsSnapshot', () {
    test('equals a snapshot of the same time and rows', () {
      expect(
        _snapshot(year: const _Year(2026)),
        _snapshot(year: const _Year(2026)),
      );
      expect(
        _snapshot(year: const _Year(2026)).hashCode,
        _snapshot(year: const _Year(2026)).hashCode,
      );
    });

    test('differs by fetch time', () {
      expect(
        _snapshot(year: const _Year(2026)),
        isNot(_snapshot(year: const _Year(2025))),
      );
    });

    test('describes itself', () {
      expect(_snapshot(year: const _Year(2026)).toString(), isNotEmpty);
    });
  });

  group('LegacyFormatsImport', () {
    test('equals an import of the same kind and snapshot', () {
      expect(_importCache(), _importCache());
      expect(_importCache().hashCode, _importCache().hashCode);
      expect(const SkipFormatsCache(), const SkipFormatsCache());
      expect(
        const SkipFormatsCache().hashCode,
        const SkipFormatsCache().hashCode,
      );
    });

    test('differs between importing and skipping', () {
      expect(_importCache(), isNot(const SkipFormatsCache()));
      expect(
        const SkipFormatsCache(),
        isNot(
          ImportFormatsCache(
            snapshot: FormatsSnapshot(
              fetchedAt: Instant(DateTime.utc(2026)),
              rows: const [],
            ),
          ),
        ),
      );
    });

    test('describes itself', () {
      expect(_importCache().toString(), isNotEmpty);
      expect(const SkipFormatsCache().toString(), isNotEmpty);
    });
  });

  group('closure', () {
    test('no TC with a virtual link is open', () {
      expect(
        aMeeting(virtualLink: aVirtualLink()).closure,
        TemporaryClosure.open,
      );
    });
  });
}

extension type const _Year(int value) {}

final Uri _link = Uri.parse('https://zoom.example/j/1');

const Mapped _mapped = Mapped(
  point: GeoPoint(latitude: Latitude(1), longitude: Longitude(2)),
);

const DialInNumber _dialIn = DialInNumber(number: PhoneNumber('1'));

const Comment _comment = Comment(text: CommentText('x'));

const NamedMunicipality _aarhus = NamedMunicipality(
  name: MunicipalityName('Aarhus'),
);

const Described _described = Described(text: FormatDescriptionText('d'));

DayFilter _friday() => DayFilter.of(weekdays: const {Weekday.friday});

FormatsSnapshot _snapshot({required _Year year}) => FormatsSnapshot(
  fetchedAt: Instant(DateTime.utc(year.value)),
  rows: [aFormatRow()],
);

const TransitLine _busFive = TransitLine(
  kind: TransitKind.bus,
  lines: TransitLines('5'),
);

const MeetingFormatCodes _codesO = MeetingFormatCodes(
  keys: [FormatKey('O')],
  sharedIds: [],
);

const HourRange _oneToTwo = HourRange(
  lower: HourOfDay(1),
  upper: HourOfDay(2),
);

DaySection _mondaySection() =>
    DaySection(weekday: Weekday.monday, meetings: [aMeeting()]);

DayFilter _fridayAndMonday() =>
    DayFilter.of(weekdays: const {Weekday.friday, Weekday.monday});

ImportFormatsCache _importCache() =>
    ImportFormatsCache(snapshot: _snapshot(year: const _Year(2026)));
