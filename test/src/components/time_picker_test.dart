import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/form/fields/time_picker.dart';
import 'package:shadcn_ui/src/components/form/form.dart';
import 'package:shadcn_ui/src/components/select.dart';
import 'package:shadcn_ui/src/components/time_picker.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadTimePicker', () {
    SemanticsNode receiver(String id, String label) {
      final node = find.semantics
          .byPredicate((node) => node.identifier == id)
          .evaluate()
          .single;
      expect(node.isMergedIntoParent, isFalse);
      expect(node.label, label);
      return node;
    }

    testWidgets('edits distinct fields and chooses the actual period', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();
      final changes = <ShadTimeOfDay?>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: ShadTimePickerFormField.period(
              id: 'appointment',
              hourIdentifier: 'appointment-hour',
              hourSemanticLabel: 'Appointment hour',
              minuteIdentifier: 'appointment-minute',
              minuteSemanticLabel: 'Appointment minute',
              secondIdentifier: 'appointment-second',
              secondSemanticLabel: 'Appointment second',
              periodIdentifier: 'appointment-period',
              periodSemanticLabel: 'Appointment period',
              jumpToNextFieldWhenFilled: false,
              initialValue: const ShadTimeOfDay(hour: 3, minute: 10, second: 5),
              onChanged: changes.add,
              validator: (time) => time?.period == ShadDayPeriod.pm
                  ? null
                  : 'Choose an afternoon time',
            ),
          ),
        ),
      );
      final form = formKey.currentState!;
      expect(form.validate(focusOnInvalid: false), isFalse);
      await tester.pump();
      expect(find.text('Choose an afternoon time'), findsOneWidget);
      expect(find.bySemanticsIdentifier('appointment'), findsNothing);

      Finder checkEditable(String id, String label, String value) {
        final editable = find.descendant(
          of: find.bySemanticsIdentifier(id),
          matching: find.byType(EditableText),
        );
        final node = receiver(id, label);
        expect(node, same(tester.getSemantics(editable)));
        expect(node.flagsCollection.isTextField, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
        expect(node.value, value);
        return editable;
      }

      Future<void> type(
        String id,
        String label,
        String before,
        String after,
      ) async {
        final editable = checkEditable(id, label, before);
        await tester.tap(find.bySemanticsIdentifier(id));
        await tester.pump();
        final editor = tester.widget<EditableText>(editable);
        expect(editor.focusNode.hasFocus, isTrue);
        tester.testTextInput.enterText(after);
        await tester.pump();
        checkEditable(id, label, after);
      }

      void checkPeriod(String value, {required bool expanded}) {
        final period = receiver('appointment-period', 'Appointment period');
        expect(period.value, value);
        expect(period.flagsCollection.isExpanded.toBoolOrNull(), expanded);
        expect(period.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      }

      checkPeriod('AM', expanded: false);
      await type('appointment-hour', 'Appointment hour', '03', '09');
      await type('appointment-minute', 'Appointment minute', '10', '42');
      checkEditable('appointment-second', 'Appointment second', '05');
      expect(
        changes.last,
        const ShadTimeOfDay(hour: 9, minute: 42, second: 5),
      );

      final pm = find.bySemanticsIdentifier('appointment-period-pm');
      expect(pm, findsNothing);
      await tester.tap(find.bySemanticsIdentifier('appointment-period'));
      await tester.pumpAndSettle();
      checkPeriod('AM', expanded: true);
      final am = receiver('appointment-period-am', 'AM');
      expect(am.flagsCollection.isSelected.toBoolOrNull(), isTrue);
      final pmNode = receiver('appointment-period-pm', 'PM');
      expect(pmNode.flagsCollection.isSelected.toBoolOrNull(), isFalse);
      expect(pmNode.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      await tester.tap(pm);
      await tester.pumpAndSettle();
      checkPeriod('PM', expanded: false);
      expect(
        find.byType(ShadOption<ShadDayPeriod>, skipOffstage: false),
        findsNothing,
      );

      const result = ShadTimeOfDay(
        hour: 9,
        minute: 42,
        second: 5,
        period: ShadDayPeriod.pm,
      );
      expect(changes, [
        const ShadTimeOfDay(hour: 9, minute: 10, second: 5),
        const ShadTimeOfDay(hour: 9, minute: 42, second: 5),
        result,
      ]);
      expect(form.value['appointment'], result);
      expect(form.validate(), isTrue);
      await tester.pump();
      expect(find.text('Choose an afternoon time'), findsNothing);
    });

    testWidgets('disabled editable and period stay unchanged after taps', (
      tester,
    ) async {
      final changes = <ShadTimeOfDay>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadTimePicker.raw(
            variant: ShadTimePickerVariant.period,
            hourIdentifier: 'disabled-hour',
            hourSemanticLabel: 'Disabled hour',
            periodIdentifier: 'disabled-period',
            periodSemanticLabel: 'Disabled period',
            initialDayPeriod: ShadDayPeriod.pm,
            initialValue: const ShadTimeOfDay(hour: 8, minute: 15, second: 0),
            enabled: false,
            onChanged: changes.add,
          ),
        ),
      );
      final hour = find.bySemanticsIdentifier('disabled-hour');
      final period = find.bySemanticsIdentifier('disabled-period');
      final editor = tester.widget<EditableText>(
        find.descendant(of: hour, matching: find.byType(EditableText)),
      );

      void checkDisabled() {
        final hourNode = receiver('disabled-hour', 'Disabled hour');
        expect(hourNode.flagsCollection.isTextField, isTrue);
        expect(hourNode.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
        expect(hourNode.value, '08');
        expect(editor.focusNode.hasFocus, isFalse);
        final periodNode = receiver('disabled-period', 'Disabled period');
        expect(periodNode.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
        expect(periodNode.flagsCollection.isExpanded.toBoolOrNull(), isFalse);
        expect(periodNode.value, 'PM');
        expect(find.byType(ShadOption<ShadDayPeriod>), findsNothing);
        expect(changes, isEmpty);
      }

      checkDisabled();
      await tester.tapAt(tester.getCenter(hour));
      await tester.pumpAndSettle();
      checkDisabled();
      await tester.tapAt(tester.getCenter(period));
      await tester.pumpAndSettle();
      checkDisabled();
    });

    testWidgets('ShadTimePicker matches goldens', (tester) async {
      await tester.pumpWidget(createTestWidget(const ShadTimePicker()));
      final editables = find.byType(EditableText);
      expect(editables, findsNWidgets(3));
      for (var index = 0; index < 3; index++) {
        expect(tester.getSemantics(editables.at(index)).identifier, isEmpty);
      }
      expect(find.byType(ShadSelect<ShadDayPeriod>), findsNothing);

      expect(
        find.byType(ShadTimePicker),
        matchesGoldenFile('goldens/time_picker.png'),
      );
    });
  });
}
