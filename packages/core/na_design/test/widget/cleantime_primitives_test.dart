@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_design/na_design.dart';
import 'package:na_kernel/na_kernel.dart';
import 'package:na_testing/na_testing.dart';

import '../support/framed.dart';
import '../support/opener.dart';

void main() {
  setUpAll(loadNaFonts);

  group('NaIconButton tones', () {
    testWidgets('every tone taps', (tester) async {
      final fixture = await _Fixture.openTones(tester: tester);

      await fixture.tapEveryTone();

      expect(fixture.results, NaTone.values);
    });

    testWidgets('every tone renders', (tester) async {
      await _Fixture.openTones(tester: tester);

      expect(find.byIcon(NaIcons.trash), findsNothing);
      await expectGolden(finder: goldenTarget, name: 'icon_button_tones');
      await expectTapTargetsAccessible(tester);
    });
  });

  group('showNaTextInputDialog', () {
    testWidgets('confirm returns the trimmed text', (tester) async {
      final fixture = await _Fixture.openTextInput(tester: tester);

      await fixture.enter(text: const NaInputText('  Anna '));
      await fixture.tapButton(key: _confirm);

      expect(
        fixture.result,
        _Fixture.entered(text: const NaInputText('Anna')),
      );
    });

    testWidgets('an empty field shows the placeholder', (tester) async {
      await _Fixture.openTextInput(tester: tester);

      expect(find.text('Ny profilnavn her'), findsOneWidget);
    });

    testWidgets('a blank name disables confirm', (tester) async {
      final fixture = await _Fixture.openTextInput(tester: tester);

      await fixture.enter(text: const NaInputText('   '));
      await fixture.tapButton(key: _confirm);
      await fixture.submitFromKeyboard();

      expect(fixture.results, isEmpty);
      expect(find.byType(NaTextInputSheet), findsOneWidget);
    });

    testWidgets('submitting from the keyboard confirms', (tester) async {
      final fixture = await _Fixture.openTextInput(tester: tester);

      await tester.enterText(find.byType(EditableText), 'Bo');
      await fixture.submitFromKeyboard();

      expect(fixture.result, _Fixture.entered(text: const NaInputText('Bo')));
    });

    testWidgets('the initial text is editable', (tester) async {
      await _Fixture.openTextInput(
        tester: tester,
        initialText: const NaInputText('Anna'),
      );

      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Anna',
      );
      expect(find.text('Ny profilnavn her'), findsNothing);
    });

    testWidgets('cancel cancels', (tester) async {
      final fixture = await _Fixture.openTextInput(tester: tester);

      await fixture.tapButton(key: _cancel);

      expect(fixture.result, isA<NaTextCancelled>());
    });

    testWidgets('the barrier cancels', (tester) async {
      final fixture = await _Fixture.openTextInput(tester: tester);

      await fixture.tapBarrier();

      expect(fixture.result, isA<NaTextCancelled>());
    });

    testWidgets('the sheet looks right and is accessible', (tester) async {
      await pumpFramed(
        tester,
        NaTextInputSheet(
          title: const NaLabel('Omdøb profil'),
          placeholder: const NaLabel('Anna'),
          controller: TextEditingController(text: 'Anna'),
          cancelLabel: const NaLabel('Afbryd'),
          confirmLabel: const NaLabel('Omdøb'),
          onDone: (entry) {},
        ),
      );

      await expectGolden(finder: goldenTarget, name: 'text_input_sheet');
      await expectAccessible(tester);
    });
  });

  group('showNaConfirmDialog', () {
    testWidgets('confirm answers confirmed', (tester) async {
      final fixture = await _Fixture.openConfirm(tester: tester);

      await fixture.tapButton(key: _confirm);

      expect(fixture.result, NaConfirmation.confirmed);
    });

    testWidgets('cancel declines', (tester) async {
      final fixture = await _Fixture.openConfirm(tester: tester);

      await fixture.tapButton(key: _cancel);

      expect(fixture.result, NaConfirmation.declined);
    });

    testWidgets('the barrier declines', (tester) async {
      final fixture = await _Fixture.openConfirm(tester: tester);

      await fixture.tapBarrier();

      expect(fixture.result, NaConfirmation.declined);
    });

    testWidgets('the sheet looks right and is accessible', (tester) async {
      await pumpFramed(
        tester,
        NaConfirmSheet(
          title: const NaLabel('Er du sikker?'),
          cancelLabel: const NaLabel('Afbryd'),
          confirmLabel: const NaLabel('Slet'),
          onAnswered: (answer) {},
        ),
      );

      await expectGolden(finder: goldenTarget, name: 'confirm_sheet');
      await expectAccessible(tester);
    });
  });

  group('showNaDatePicker', () {
    testWidgets('picks the date the wheels show', (tester) async {
      final fixture = await _Fixture.openDatePicker(tester: tester);

      await fixture.turn(wheel: _DateWheel.year, steps: const _WheelSteps(-1));
      await fixture.turn(wheel: _DateWheel.month, steps: const _WheelSteps(2));
      await fixture.turn(wheel: _DateWheel.day, steps: const _WheelSteps(4));
      await fixture.tapButton(key: _confirm);

      expect(
        fixture.result,
        _Fixture.picked(date: const LocalDate(year: 2019, month: 7, day: 7)),
      );
    });

    testWidgets('a future day snaps back to today', (tester) async {
      final fixture = await _Fixture.openDatePicker(
        tester: tester,
        initial: _today,
      );

      await fixture.turn(wheel: _DateWheel.day, steps: const _WheelSteps(15));
      await fixture.tapButton(key: _confirm);

      expect(fixture.result, _Fixture.picked(date: _today));
    });

    testWidgets('a future month snaps back to today', (tester) async {
      final fixture = await _Fixture.openDatePicker(
        tester: tester,
        initial: _today,
      );

      await fixture.turn(wheel: _DateWheel.month, steps: const _WheelSteps(2));
      await fixture.tapButton(key: _confirm);

      expect(fixture.result, _Fixture.picked(date: _today));
    });

    testWidgets('a day the month does not have is clamped', (tester) async {
      final fixture = await _Fixture.openDatePicker(
        tester: tester,
        initial: const LocalDate(year: 2023, month: 1, day: 31),
      );

      await fixture.turn(wheel: _DateWheel.month, steps: const _WheelSteps(1));
      await fixture.tapButton(key: _confirm);

      expect(
        fixture.result,
        _Fixture.picked(date: const LocalDate(year: 2023, month: 2, day: 28)),
      );
    });

    testWidgets('leap days exist only in leap years', (tester) async {
      final fixture = await _Fixture.openDatePicker(
        tester: tester,
        initial: const LocalDate(year: 2024, month: 2, day: 29),
      );

      await fixture.turn(wheel: _DateWheel.year, steps: const _WheelSteps(1));
      await fixture.tapButton(key: _confirm);

      expect(
        fixture.result,
        _Fixture.picked(date: const LocalDate(year: 2025, month: 2, day: 28)),
      );
    });

    testWidgets('cancel keeps nothing', (tester) async {
      final fixture = await _Fixture.openDatePicker(tester: tester);

      await fixture.turn(wheel: _DateWheel.year, steps: const _WheelSteps(-3));
      await fixture.tapButton(key: _cancel);

      expect(fixture.result, isA<NaDateCancelled>());
    });

    testWidgets('each wheel is an adjustable control', (tester) async {
      await _Fixture.openDatePicker(tester: tester);

      expect(
        tester.getSemantics(find.byKey(const Key('na-date-wheel-month'))),
        matchesSemantics(
          label: 'Måned',
          value: 'maj',
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
    });

    testWidgets('the wheels follow semantic steps', (tester) async {
      final fixture = await _Fixture.openDatePicker(tester: tester);

      await fixture.increase(wheel: const NaLabel('Dag'));
      await fixture.decrease(wheel: const NaLabel('År'));
      await fixture.tapButton(key: _confirm);

      expect(
        fixture.result,
        _Fixture.picked(date: const LocalDate(year: 2019, month: 5, day: 4)),
      );
    });

    testWidgets('the picker looks right and is accessible', (tester) async {
      await pumpFramed(
        tester,
        NaDatePicker(
          wheels: NaDateWheels.at(date: _today, first: _first),
          initial: _today,
          first: _first,
          last: _today,
          labels: _wheelLabels,
          cancelLabel: const NaLabel('Annuller'),
          confirmLabel: const NaLabel('OK'),
          onDone: (choice) {},
        ),
      );

      await expectGolden(finder: goldenTarget, name: 'date_picker');
      await expectTapTargetsAccessible(tester);
    });
  });

  group('NaCarousel', () {
    testWidgets('shows the page dots', (tester) async {
      await _Fixture.openCarousel(tester: tester);

      expect(find.byKey(const Key('na-page-dots')), findsOneWidget);
      await expectGolden(finder: goldenTarget, name: 'carousel');
    });

    testWidgets('swipes between pages', (tester) async {
      final fixture = await _Fixture.openCarousel(tester: tester);

      await fixture.swipe();

      expect(find.text('Bo'), findsOneWidget);
    });

    testWidgets('moves the dots', (tester) async {
      final fixture = await _Fixture.openCarousel(tester: tester);

      await fixture.swipe();

      expect(find.bySemanticsLabel(RegExp('Kort 2 af 2')), findsOneWidget);
    });

    testWidgets('one page hides the dots', (tester) async {
      await _Fixture.openCarousel(
        tester: tester,
        pages: const [NaLabel('Anna')],
        pageLabels: const [NaLabel('Kort 1 af 1')],
        backdrop: NaBackdrop.primary,
      );

      expect(find.byKey(const Key('na-page-dots')), findsNothing);
    });
  });
}

const Key _confirm = Key('na-dialog-confirm');

const Key _cancel = Key('na-dialog-cancel');

const NaDateWheelLabels _wheelLabels = NaDateWheelLabels(
  day: NaLabel('Dag'),
  month: NaLabel('Måned'),
  year: NaLabel('År'),
  monthNames: [
    NaLabel('januar'),
    NaLabel('februar'),
    NaLabel('marts'),
    NaLabel('april'),
    NaLabel('maj'),
    NaLabel('juni'),
    NaLabel('juli'),
    NaLabel('august'),
    NaLabel('september'),
    NaLabel('oktober'),
    NaLabel('november'),
    NaLabel('december'),
  ],
);

const LocalDate _today = LocalDate(year: 2026, month: 9, day: 10);

const LocalDate _first = LocalDate(year: 1950, month: 1, day: 1);

enum _DateWheel { day, month, year }

extension type const _WheelSteps(int count) {}

final class _Fixture<R> {
  const _Fixture._({required WidgetTester tester, required ResultLog<R> log})
    : _tester = tester,
      _log = log;

  final WidgetTester _tester;
  final ResultLog<R> _log;

  static Future<_Fixture<NaTone>> openTones({
    required WidgetTester tester,
  }) async {
    final log = ResultLog<NaTone>();
    await pumpFramed(
      tester,
      Row(
        children: NaTone.values
            .map(
              (tone) => NaIconButton(
                key: _toneKey(tone: tone),
                icon: NaIcons.edit,
                label: tone.name,
                tone: tone,
                onPressed: () => log.results.add(tone),
              ),
            )
            .toList(),
      ),
    );
    return _Fixture._(tester: tester, log: log);
  }

  static Future<_Fixture<NaTextEntry>> openTextInput({
    required WidgetTester tester,
    NaInputText initialText = const NaInputText(''),
  }) => _open(
    tester: tester,
    open: (context) => showNaTextInputDialog(
      context: context,
      title: const NaLabel('Ny profil'),
      placeholder: const NaLabel('Ny profilnavn her'),
      initialText: initialText,
      cancelLabel: const NaLabel('Afbryd'),
      confirmLabel: const NaLabel('Opret'),
    ),
  );

  static Future<_Fixture<NaConfirmation>> openConfirm({
    required WidgetTester tester,
  }) => _open(
    tester: tester,
    open: (context) => showNaConfirmDialog(
      context: context,
      title: const NaLabel('Er du sikker?'),
      cancelLabel: const NaLabel('Afbryd'),
      confirmLabel: const NaLabel('Slet'),
    ),
  );

  static Future<_Fixture<NaDateChoice>> openDatePicker({
    required WidgetTester tester,
    LocalDate initial = const LocalDate(year: 2020, month: 5, day: 3),
  }) => _open(
    tester: tester,
    open: (context) => showNaDatePicker(
      context: context,
      initial: initial,
      first: _first,
      last: _today,
      labels: _wheelLabels,
      cancelLabel: const NaLabel('Annuller'),
      confirmLabel: const NaLabel('OK'),
    ),
  );

  static Future<_Fixture<NaLabel>> openCarousel({
    required WidgetTester tester,
    List<NaLabel> pages = const [NaLabel('Anna'), NaLabel('Bo')],
    List<NaLabel> pageLabels = const [
      NaLabel('Kort 1 af 2'),
      NaLabel('Kort 2 af 2'),
    ],
    NaBackdrop backdrop = NaBackdrop.surface,
  }) async {
    await pumpFramed(
      tester,
      NaCarousel(
        pages: pages.map((page) => NaCard(child: Text(page.value))).toList(),
        pageLabels: pageLabels,
        backdrop: backdrop,
      ),
    );
    return _Fixture._(tester: tester, log: ResultLog<NaLabel>());
  }

  static Future<_Fixture<T>> _open<T>({
    required WidgetTester tester,
    required Future<T> Function(BuildContext context) open,
  }) async {
    final log = await pumpOpener<T>(tester: tester, open: open);
    return _Fixture._(tester: tester, log: log);
  }

  static Key _toneKey({required NaTone tone}) => Key('tone-${tone.name}');

  static Matcher entered({required NaInputText text}) =>
      isA<NaTextEntered>().having((entry) => entry.text, 'text', text);

  static Matcher picked({required LocalDate date}) =>
      isA<NaDatePicked>().having((choice) => choice.date, 'date', date);

  List<R> get results => _log.results;

  R get result => _log.results.single;

  Future<void> tapEveryTone() async {
    for (final tone in NaTone.values) {
      await _tester.tap(find.byKey(_toneKey(tone: tone)));
    }
  }

  Future<void> enter({required NaInputText text}) async {
    await _tester.enterText(find.byType(EditableText), text.value);
    await _tester.pump();
  }

  Future<void> submitFromKeyboard() async {
    await _tester.testTextInput.receiveAction(TextInputAction.done);
    await _tester.pumpAndSettle();
  }

  Future<void> tapButton({required Key key}) => tapKey(_tester, key);

  Future<void> tapBarrier() async {
    await _tester.tapAt(const Offset(5, 5));
    await _tester.pumpAndSettle();
  }

  Future<void> turn({
    required _DateWheel wheel,
    required _WheelSteps steps,
  }) async {
    await _tester.drag(
      find.byKey(Key('na-date-wheel-${wheel.name}')),
      Offset(0, -NaDatePicker.itemExtent * steps.count),
    );
    await _tester.pumpAndSettle();
  }

  Future<void> increase({required NaLabel wheel}) async {
    _tester.semantics.increase(find.semantics.byLabel(wheel.value));
    await _tester.pumpAndSettle();
  }

  Future<void> decrease({required NaLabel wheel}) async {
    _tester.semantics.decrease(find.semantics.byLabel(wheel.value));
    await _tester.pumpAndSettle();
  }

  Future<void> swipe() async {
    await _tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await _tester.pumpAndSettle();
  }
}
