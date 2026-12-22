import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/calendar.dart';
import 'package:shadcn_ui/src/components/date_picker.dart';
import 'package:shadcn_ui/src/components/form/fields/date_picker.dart';
import 'package:shadcn_ui/src/components/popover.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  Finder checkTrigger(
    WidgetTester tester,
    String identifier,
    String label, {
    required bool expanded,
    bool enabled = true,
    String value = '',
  }) {
    final semantics = find.semantics.byPredicate(
      (node) => node.identifier == identifier,
    );
    final node = semantics.evaluate().single;
    final receiver = find.bySemanticsIdentifier(identifier);
    expect(tester.getSemantics(receiver), same(node));
    expect(node.isMergedIntoParent, isFalse);
    expect(node.rect.size, tester.getSize(receiver));
    expect(node.label, label);
    expect(node.value, value);
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
    expect(node.flagsCollection.isExpanded.toBoolOrNull(), expanded);
    expect(
      find.semantics
          .descendant(
            of: semantics,
            matching: find.semantics.byAction(SemanticsAction.tap),
            matchRoot: true,
          )
          .evaluate(),
      hasLength(enabled ? 1 : 0),
    );
    return receiver;
  }

  final calendar = find.byType(ShadCalendar, skipOffstage: false);

  group('ShadDatePicker', () {
    testWidgets('ShadDatePicker matches goldens', (tester) async {
      await tester.pumpWidget(createTestWidget(const ShadDatePicker()));

      expect(
        find.byType(ShadDatePicker),
        matchesGoldenFile('goldens/date_picker.png'),
      );
    });

    testWidgets('identified trigger follows the real calendar and choice', (
      tester,
    ) async {
      final controller = ShadPopoverController();
      addTearDown(controller.dispose);
      final months = <DateTime>[];
      final choices = <DateTime?>[];
      await tester.pumpWidget(
        createTestWidget(
          Center(
            child: ShadDatePicker(
              identifier: 'booking-date',
              semanticLabel: 'Booking date',
              initialMonth: DateTime(2025, 3),
              popoverController: controller,
              onMonthChanged: months.add,
              onChanged: choices.add,
              formatDate: (date) => '${date.month}/${date.day}',
            ),
          ),
        ),
      );

      Finder trigger({required bool expanded, String value = ''}) =>
          checkTrigger(
            tester,
            'booking-date',
            'Booking date',
            expanded: expanded,
            value: value,
          );
      final day = find.bySemanticsIdentifier('booking-date-day-2025-04-15');
      expect(calendar, findsNothing);
      expect(day, findsNothing);
      await tester.tap(trigger(expanded: false), kind: PointerDeviceKind.touch);
      await tester.pumpAndSettle();
      trigger(expanded: true);
      expect(calendar, findsOneWidget);
      expect(find.bySemanticsIdentifier('booking-date-prev'), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier('booking-date-next'));
      await tester.pumpAndSettle();
      expect(months, [DateTime(2025, 4)]);

      final dayNode = tester.getSemantics(day);
      expect(dayNode.label, 'Tuesday, April 15, 2025');
      expect(dayNode.flagsCollection.isSelected.toBoolOrNull(), isFalse);
      await tester.tap(day);
      await tester.pumpAndSettle();
      expect(choices, [DateTime(2025, 4, 15)]);
      expect(
        tester.getSemantics(day).flagsCollection.isSelected.toBoolOrNull(),
        isTrue,
      );
      trigger(expanded: true, value: '4/15');
      expect(find.text('4/15'), findsOneWidget);

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      trigger(expanded: false, value: '4/15');
      expect(calendar, findsNothing);
      expect(day, findsNothing);
      expect(choices, [DateTime(2025, 4, 15)]);

      controller.show();
      await tester.pumpAndSettle();
      trigger(expanded: true, value: '4/15');
      expect(calendar, findsOneWidget);
      controller.hide();
      await tester.pumpAndSettle();
      trigger(expanded: false, value: '4/15');
      expect(calendar, findsNothing);
    });

    testWidgets('range stays open for its start and closes on completion', (
      tester,
    ) async {
      final changes = <ShadDateTimeRange?>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadDatePicker.range(
            identifier: 'stay-dates',
            semanticLabel: 'Stay dates',
            width: 400,
            buttonChild: const Text('Custom range trigger'),
            initialMonth: DateTime(2025, 3),
            closeOnSelection: true,
            onRangeChanged: changes.add,
            formatDateRange: (range) =>
                '${range.start!.day}-${range.end?.day ?? ''}',
          ),
        ),
      );

      Finder trigger({required bool expanded, String value = ''}) =>
          checkTrigger(
            tester,
            'stay-dates',
            'Stay dates',
            expanded: expanded,
            value: value,
          );
      await tester.tap(trigger(expanded: false));
      await tester.pumpAndSettle();
      trigger(expanded: true);
      await tester.tap(find.bySemanticsIdentifier('stay-dates-day-2025-03-10'));
      await tester.pumpAndSettle();
      final start = DateTime(2025, 3, 10);
      final partial = ShadDateTimeRange(start: start);
      expect(changes, [partial]);
      trigger(expanded: true, value: '10-');
      expect(calendar, findsOneWidget);

      final endDay = find.bySemanticsIdentifier('stay-dates-day-2025-03-12');
      await tester.tap(endDay);
      await tester.pumpAndSettle();
      expect(changes, [
        partial,
        ShadDateTimeRange(start: start, end: DateTime(2025, 3, 12)),
      ]);
      trigger(expanded: false, value: '10-12');
      expect(calendar, findsNothing);
      expect(endDay, findsNothing);
      expect(find.text('Custom range trigger'), findsOneWidget);
    });

    testWidgets('disabled raw trigger does not call its press override', (
      tester,
    ) async {
      var presses = 0;
      await tester.pumpWidget(
        createTestWidget(
          ShadDatePicker.raw(
            variant: ShadDatePickerVariant.single,
            identifier: 'disabled-date',
            semanticLabel: 'Disabled date',
            selected: DateTime(2025, 3, 15),
            formatDate: (date) => 'Day ${date.day}',
            enabled: false,
            onPressed: () => presses++,
          ),
        ),
      );

      final trigger = checkTrigger(
        tester,
        'disabled-date',
        'Disabled date',
        expanded: false,
        enabled: false,
        value: 'Day 15',
      );
      await tester.tap(trigger, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(presses, 0);
      expect(calendar, findsNothing);
    });

    testWidgets('form selection dismisses before the host saves its value', (
      tester,
    ) async {
      final field = GlobalKey<FormFieldState<DateTime>>();
      final changes = <DateTime?>[];
      final saves = <DateTime?>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadDatePickerFormField(
            key: field,
            identifier: 'form-date',
            semanticLabel: 'Form date',
            initialMonth: DateTime(2025, 3),
            formatDate: (date) => 'Day ${date.day}',
            closeOnSelection: true,
            onChanged: changes.add,
            onSaved: saves.add,
          ),
        ),
      );

      await tester.tap(
        checkTrigger(tester, 'form-date', 'Form date', expanded: false),
      );
      await tester.pumpAndSettle();
      checkTrigger(tester, 'form-date', 'Form date', expanded: true);
      expect(calendar, findsOneWidget);
      final day = find.bySemanticsIdentifier('form-date-day-2025-03-15');
      await tester.tap(day);
      await tester.pumpAndSettle();
      final choice = DateTime(2025, 3, 15);
      expect(changes, [choice]);
      expect(field.currentState!.value, choice);
      expect(saves, isEmpty);
      expect(calendar, findsNothing);
      expect(day, findsNothing);
      checkTrigger(
        tester,
        'form-date',
        'Form date',
        expanded: false,
        value: 'Day 15',
      );

      field.currentState!.save();
      expect(saves, [choice]);
    });

    testWidgets('omitted semantics preserve the visible trigger and calendar', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadDatePicker(
            selected: DateTime(2025, 3, 15),
            initialMonth: DateTime(2025, 3),
            formatDate: (date) => 'Day ${date.day}',
          ),
        ),
      );

      final node = find.semantics
          .byPredicate((node) => node.flagsCollection.isButton)
          .evaluate()
          .single;
      expect(node.identifier, isEmpty);
      expect(node.value, isEmpty);
      expect(node.flagsCollection.isExpanded.toBoolOrNull(), isNull);
      expect(find.semantics.byLabel('Day 15').evaluate(), hasLength(1));

      await tester.tap(find.text('Day 15'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ShadCalendar>(calendar).semanticIdentifierPrefix,
        isNull,
      );
    });
  });
}
