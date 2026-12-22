import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/calendar.dart'; // Adjust import path based on your project structure
import 'package:shadcn_ui/src/components/icon_button.dart';
import 'package:shadcn_ui/src/utils/extensions/date_time.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(
        body: child,
      ),
    );
  }

  Finder checkReceiver(
    WidgetTester tester,
    String identifier,
    String label, {
    required bool enabled,
    bool? selected,
  }) {
    final semanticFinder = find.semantics.byPredicate(
      (node) => node.identifier == identifier,
    );
    final node = semanticFinder.evaluate().single;
    final receiver = find.bySemanticsIdentifier(identifier);
    expect(tester.getSemantics(receiver), same(node));
    expect(node.isMergedIntoParent, isFalse);
    expect(node.rect.size, tester.getSize(receiver));
    expect(node.label, label);
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
    expect(node.flagsCollection.isSelected.toBoolOrNull(), selected);
    expect(
      find.semantics
          .descendant(
            of: semanticFinder,
            matching: find.semantics.byAction(SemanticsAction.tap),
            matchRoot: true,
          )
          .evaluate(),
      hasLength(enabled ? 1 : 0),
    );
    return receiver;
  }

  group('ShadCalendar', () {
    testWidgets('outside days have full-date IDs, selection and eligibility', (
      tester,
    ) async {
      final march = DateTime(2025, 3);
      final april = DateTime(2025, 4);
      final changes = <DateTime?>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            semanticIdentifierPrefix: 'booking-calendar',
            initialMonth: march,
            selected: march,
            weekStartsOn: DateTime.monday,
            showOutsideDays: true,
            selectableDayPredicate: (day) => !day.isAfter(april),
            onChanged: changes.add,
          ),
        ),
      );

      const marchId = 'booking-calendar-day-2025-03-01';
      const aprilId = 'booking-calendar-day-2025-04-01';
      const marchLabel = 'Saturday, March 1, 2025';
      const aprilLabel = 'Tuesday, April 1, 2025';
      checkReceiver(tester, marchId, marchLabel, enabled: true, selected: true);
      final boundary = checkReceiver(
        tester,
        aprilId,
        aprilLabel,
        enabled: true,
        selected: false,
      );
      final disabled = checkReceiver(
        tester,
        'booking-calendar-day-2025-04-02',
        'Wednesday, April 2, 2025',
        enabled: false,
        selected: false,
      );
      expect(find.text('1'), findsNWidgets(2));
      await tester.tap(disabled);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      checkReceiver(tester, marchId, marchLabel, enabled: true, selected: true);
      checkReceiver(
        tester,
        aprilId,
        aprilLabel,
        enabled: true,
        selected: false,
      );

      await tester.tap(boundary);
      await tester.pumpAndSettle();
      expect(changes, [april]);
      checkReceiver(tester, aprilId, aprilLabel, enabled: true, selected: true);
      final previous = checkReceiver(
        tester,
        marchId,
        marchLabel,
        enabled: true,
        selected: false,
      );
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(changes, [april, march]);
      checkReceiver(tester, marchId, marchLabel, enabled: true, selected: true);
      checkReceiver(
        tester,
        aprilId,
        aprilLabel,
        enabled: true,
        selected: false,
      );
    });

    testWidgets('deselection refreshes the identified day', (tester) async {
      final day = DateTime(2025, 3);
      final changes = <DateTime?>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            semanticIdentifierPrefix: 'calendar',
            initialMonth: day,
            selected: day,
            allowDeselection: true,
            onChanged: changes.add,
          ),
        ),
      );

      const id = 'calendar-day-2025-03-01';
      const label = 'Saturday, March 1, 2025';
      final receiver = checkReceiver(
        tester,
        id,
        label,
        enabled: true,
        selected: true,
      );
      await tester.tap(receiver);
      await tester.pumpAndSettle();
      expect(changes, [null]);
      checkReceiver(tester, id, label, enabled: true, selected: false);
    });

    testWidgets('localised month receivers enforce bounds across a year', (
      tester,
    ) async {
      final december = DateTime(2024, 12);
      final january = DateTime(2025);
      final months = <DateTime>[];
      await tester.pumpWidget(
        ShadApp(
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          home: Scaffold(
            body: ShadCalendar(
              semanticIdentifierPrefix: 'calendar',
              initialMonth: december,
              fromMonth: DateTime(2024, 12, 15),
              toMonth: DateTime(2025, 1, 18),
              onMonthChanged: months.add,
              captionLayout: ShadCalendarCaptionLayout.dropdown,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Finder previous({required bool enabled}) => checkReceiver(
        tester,
        'calendar-prev',
        'Mois précédent',
        enabled: enabled,
      );
      Finder next({required bool enabled}) => checkReceiver(
        tester,
        'calendar-next',
        'Mois suivant',
        enabled: enabled,
      );
      void januaryFirst() {
        checkReceiver(
          tester,
          'calendar-day-2025-01-01',
          'mercredi 1 janvier 2025',
          enabled: true,
          selected: false,
        );
      }

      januaryFirst(); // An allowed outside day in December's grid.
      await tester.tap(previous(enabled: false));
      await tester.pumpAndSettle();
      expect(months, isEmpty);
      await tester.tap(next(enabled: true));
      await tester.pumpAndSettle();
      expect(months, [january]);
      januaryFirst(); // The same identifier when January owns the day.
      await tester.tap(next(enabled: false));
      await tester.pumpAndSettle();
      expect(months, [january]);
      await tester.tap(previous(enabled: true));
      await tester.pumpAndSettle();
      expect(months, [january, december]);
      previous(enabled: false);
      next(enabled: true);
    });

    testWidgets('overlapping month grids do not identify either date copy', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.multiple(
            semanticIdentifierPrefix: 'calendar',
            initialMonth: DateTime(2025, 3),
            selected: [DateTime(2025, 4)],
            numberOfMonths: 2,
            reverseMonths: true,
            weekStartsOn: DateTime.monday,
            showOutsideDays: true,
          ),
        ),
      );

      final copies = find.semantics
          .byLabel('Tuesday, April 1, 2025')
          .evaluate();
      expect(copies, hasLength(2));
      for (final node in copies) {
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isSelected.toBoolOrNull(), isTrue);
        expect(node.identifier, isEmpty);
      }
      expect(
        find.bySemanticsIdentifier('calendar-day-2025-04-01'),
        findsNothing,
      );
      checkReceiver(tester, 'calendar-prev', 'Previous month', enabled: true);
      checkReceiver(tester, 'calendar-next', 'Next month', enabled: true);
    });

    testWidgets('raw range days leave the selected flag unspecified', (
      tester,
    ) async {
      final start = DateTime(2025, 3);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.raw(
            variant: ShadCalendarVariant.range,
            semanticIdentifierPrefix: 'calendar',
            initialMonth: start,
            selectedRange: ShadDateTimeRange(start: start, end: start),
          ),
        ),
      );
      checkReceiver(
        tester,
        'calendar-day-2025-03-01',
        'Saturday, March 1, 2025',
        enabled: true,
      );
    });

    testWidgets('without metadata, day text and activation are unchanged', (
      tester,
    ) async {
      final first = DateTime(2025, 3);
      final changes = <DateTime?>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: first,
            showOutsideDays: false,
            onChanged: changes.add,
          ),
        ),
      );
      expect(find.semantics.byLabel('1').evaluate(), hasLength(1));
      final buttons = find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isButton,
          )
          .evaluate();
      expect(buttons, hasLength(33));
      for (final node in buttons) {
        expect(node.identifier, isEmpty);
        expect(node.flagsCollection.isSelected.toBoolOrNull(), isNull);
      }
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      expect(changes, [first]);
    });

    testWidgets('renders single variant correctly', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now();
      final initialMonth = DateTime(now.year, now.month);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: initialMonth,
          ),
        ),
      );

      // Check if the current month is displayed in the header
      final monthYearText = DateFormat('MMMM y').format(initialMonth);
      expect(find.text(monthYearText), findsOneWidget);

      // Check navigation buttons are present
      expect(find.byType(ShadIconButton), findsNWidgets(2));

      // Check weekday names are rendered (default 7 days)
      expect(find.byType(GridView), findsOneWidget);

      // Find the Column containing the calendar month (header, weekdays, grid)
      final monthColumnFinder = find.ancestor(
        of: find.byType(GridView).first,
        matching: find.byType(Column),
      );
      expect(monthColumnFinder, findsOneWidget);

      // Find the Row within the Column that has exactly 7 Text children
      // (weekdays)
      final weekdayRowFinder = find.descendant(
        of: monthColumnFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Row &&
              tester
                      .widgetList(
                        find.descendant(
                          of: find.byWidget(widget),
                          matching: find.byType(Text),
                        ),
                      )
                      .length ==
                  7,
          description: 'Row with 7 Text children (weekdays)',
        ),
      );
      expect(weekdayRowFinder, findsOneWidget);

      final weekdayTexts = tester.widgetList(
        find.descendant(
          of: weekdayRowFinder,
          matching: find.byType(Text),
        ),
      );
      expect(weekdayTexts.length, 7); // 7 weekdays
    });

    testWidgets('renders multiple variant correctly', (
      WidgetTester tester,
    ) async {
      final now = DateTime(2024);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.multiple(
            initialMonth: DateTime(2024),
            selected: const [],
          ),
        ),
      );

      // Check if the current month is displayed
      final monthYearText = DateFormat('MMMM y').format(now.startOfMonth);
      expect(find.text(monthYearText), findsOneWidget);

      // Check basic layout (GridView for days)
      expect(find.byType(GridView), findsOneWidget);
    });

    testWidgets('renders range variant correctly', (WidgetTester tester) async {
      final now = DateTime(2024);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.range(
            initialMonth: DateTime(2024),
          ),
        ),
      );

      // Check if the current month is displayed
      final monthYearText = DateFormat('MMMM y').format(now.startOfMonth);
      expect(find.text(monthYearText), findsOneWidget);

      // Check basic layout (GridView for days)
      expect(find.byType(GridView), findsOneWidget);
    });

    testWidgets('displays initial month correctly', (
      WidgetTester tester,
    ) async {
      final initialMonth = DateTime(2023, 10);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: initialMonth,
          ),
        ),
      );

      // Check if the initial month is displayed
      final monthYearText = DateFormat('MMMM y').format(initialMonth);
      expect(find.text(monthYearText), findsOneWidget);

      // Check a specific date from October 2023 is rendered
      expect(find.text('15'), findsOneWidget);
    });

    testWidgets('selects date in single variant', (WidgetTester tester) async {
      DateTime? selectedDate;
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            onChanged: (date) => selectedDate = date,
          ),
        ),
      );

      // Tap a day button (e.g., day 15)
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();

      // Verify onChanged was called with the selected date
      expect(selectedDate, isNotNull);
      expect(selectedDate!.day, 15);

      // Check the selected day button has the primary variant
      final selectedButtonFinder = find.ancestor(
        of: find.text('15'),
        matching: find.byType(ShadButton),
      );
      final selectedButton = tester.widget<ShadButton>(selectedButtonFinder);
      expect(selectedButton.variant, ShadButtonVariant.primary);
    });

    testWidgets('selects multiple dates in multiple variant', (
      WidgetTester tester,
    ) async {
      var selectedDates = <DateTime>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.multiple(
            initialMonth: DateTime(2024),
            onChanged: (dates) => selectedDates = dates,
          ),
        ),
      );

      // Tap two days (e.g., 15 and 16)
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('16'));
      await tester.pumpAndSettle();

      // Verify onMultipleChanged was called with both dates
      expect(selectedDates.length, 2);
      expect(selectedDates.any((d) => d.day == 15), true);
      expect(selectedDates.any((d) => d.day == 16), true);
    });

    testWidgets('selects date range in range variant', (
      WidgetTester tester,
    ) async {
      ShadDateTimeRange? selectedRange;
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.range(
            initialMonth: DateTime(2024),
            onChanged: (range) => selectedRange = range,
          ),
        ),
      );

      // Tap start and end days (e.g., 10 and 15)
      await tester.tap(find.text('10'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();

      // Verify onRangeChanged was called with the range
      expect(selectedRange, isNotNull);
      expect(selectedRange!.start!.day, 10);
      expect(selectedRange!.end!.day, 15);

      // Check start and end buttons have the selected variant
      final startButtonFinder = find.ancestor(
        of: find.text('10'),
        matching: find.byType(ShadButton),
      );
      final endButtonFinder = find.ancestor(
        of: find.text('15'),
        matching: find.byType(ShadButton),
      );
      expect(
        tester.widget<ShadButton>(startButtonFinder).variant,
        ShadButtonVariant.primary,
      );
      expect(
        tester.widget<ShadButton>(endButtonFinder).variant,
        ShadButtonVariant.primary,
      );
    });

    testWidgets('navigates to previous and next months', (
      WidgetTester tester,
    ) async {
      final initialMonth = DateTime(2023, 10);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: initialMonth,
          ),
        ),
      );

      // Check initial month
      expect(find.text('October 2023'), findsOneWidget);

      // Tap forward navigation button
      final forwardButtonFinder = find.byIcon(LucideIcons.chevronRight);
      await tester.tap(forwardButtonFinder);
      await tester.pumpAndSettle();

      // Check next month
      expect(find.text('November 2023'), findsOneWidget);

      // Tap back navigation button
      final backButtonFinder = find.byIcon(LucideIcons.chevronLeft);
      await tester.tap(backButtonFinder);
      await tester.pumpAndSettle();

      // Check previous month
      expect(find.text('October 2023'), findsOneWidget);
    });
    group('Keyboard navigation', () {
      /// Press Tab until the target day button is focused
      Future<void> focusDay(
        WidgetTester tester,
        String dayText, {
        int maxTabs = 31,
      }) async {
        final finder = find.text(dayText).first;

        for (var i = 0; i < maxTabs; i++) {
          final semantics = tester.getSemantics(finder);
          if (semantics.flagsCollection.isFocused.toBoolOrNull() ?? false) {
            return;
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }

        // Final check
        final finalSemantics = tester.getSemantics(finder);
        expect(
          finalSemantics.flagsCollection.isFocused,
          isTrue,
          reason: 'Could not focus day $dayText after $maxTabs tabs',
        );
      }

      /// Press a key and pump
      Future<void> pressKey(WidgetTester tester, LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      /// Check if a day is focused
      bool isFocused(WidgetTester tester, String dayText) {
        final finder = find.text(dayText).first;
        final semantics = tester.getSemantics(finder);
        return semantics.flagsCollection.isFocused.toBoolOrNull() ?? false;
      }

      testWidgets('GIVEN a day button is focused '
          'AND right arrow key is pressed '
          'THEN focus moves to the next day', (WidgetTester tester) async {
        await tester.pumpWidget(
          createTestWidget(
            ShadCalendar(initialMonth: DateTime(2025, 9)),
          ),
        );

        await focusDay(tester, '1');

        expect(isFocused(tester, '1'), isTrue);

        await pressKey(tester, LogicalKeyboardKey.arrowRight);

        expect(isFocused(tester, '2'), isTrue);
      });

      testWidgets('GIVEN a day button is focused '
          'AND left arrow key is pressed '
          'THEN focus moves to the previous day', (WidgetTester tester) async {
        await tester.pumpWidget(
          createTestWidget(
            ShadCalendar(initialMonth: DateTime(2025, 9)),
          ),
        );

        await focusDay(tester, '1');

        expect(isFocused(tester, '1'), isTrue);

        await pressKey(tester, LogicalKeyboardKey.arrowRight);
        await pressKey(tester, LogicalKeyboardKey.arrowLeft);

        expect(isFocused(tester, '1'), isTrue);
      });

      testWidgets('GIVEN a day button is focused '
          'AND there is a day right above it '
          'AND arrow-up is pressed '
          'THEN focus moves to the day right above', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          createTestWidget(
            ShadCalendar(initialMonth: DateTime(2025, 9)),
          ),
        );

        await focusDay(tester, '8');

        expect(isFocused(tester, '8'), isTrue);

        await pressKey(tester, LogicalKeyboardKey.arrowUp);

        expect(isFocused(tester, '1'), isTrue);
      });

      testWidgets('GIVEN a day button is focused '
          'AND there is a day right below it '
          'AND arrow-down is pressed '
          'THEN focus moves to the day below below', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          createTestWidget(
            ShadCalendar(
              initialMonth: DateTime(2025, 9),
            ),
          ),
        );

        await focusDay(tester, '1');

        expect(isFocused(tester, '1'), isTrue);

        await pressKey(tester, LogicalKeyboardKey.arrowDown);

        expect(isFocused(tester, '8'), isTrue);
      });
    });

    testWidgets('applies custom day button size correctly', (
      WidgetTester tester,
    ) async {
      const customDayButtonSize = 50.0;
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            dayButtonSize: customDayButtonSize,
          ),
        ),
      );

      // Check a day button has the custom size
      final dayButtonFinder = find.ancestor(
        of: find.text('15'),
        matching: find.byType(ShadButton),
      );
      expect(dayButtonFinder, findsOneWidget);
      final dayButton = tester.widget<ShadButton>(dayButtonFinder);
      expect(dayButton.width, customDayButtonSize);
      expect(dayButton.height, customDayButtonSize);
    });

    testWidgets('displays week numbers when enabled', (
      WidgetTester tester,
    ) async {
      final date = DateTime(2025, 2);
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            selected: DateTime(2024, 12),
            showWeekNumbers: true,
            initialMonth: DateTime(2024),
          ),
        ),
      );

      // Check week numbers header (#) is rendered
      expect(find.text('#'), findsOneWidget);

      // Check a week number is rendered (e.g., for the current week)
      final weekNumber = date.weekNumber.toString();
      // 2 because there is also the day button with the same text
      expect(find.text(weekNumber), findsNWidgets(2));

      // Check grid has 8 columns (7 days + 1 for week numbers)
      final gridFinder = find.byType(GridView);
      expect(gridFinder, findsWidgets);
      final grid = tester.widget<GridView>(gridFinder.first);
      expect(
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        8,
      );
    });

    testWidgets('ShadCalendar matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            fromMonth: DateTime(2023),
            toMonth: DateTime(2024, 12),
            hideNavigation: true,
            captionLayout: ShadCalendarCaptionLayout.label,
            showWeekNumbers: false,
            showOutsideDays: false,
            fixedWeeks: false,
            hideWeekdayNames: false,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar.png'),
      );
    });

    testWidgets('ShadCalendar hideNavigation false matches goldens', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            fromMonth: DateTime(2023),
            toMonth: DateTime(2024, 12),
            hideNavigation: false,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar_no_hide_navigation.png'),
      );
    });

    testWidgets('ShadCalendar showWeekNumbers matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            fromMonth: DateTime(2023),
            toMonth: DateTime(2024, 12),
            showWeekNumbers: true,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar_show_week_numbers.png'),
      );
    });

    testWidgets('ShadCalendar fixedWeeks matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            fromMonth: DateTime(2023),
            toMonth: DateTime(2024, 12),
            captionLayout: ShadCalendarCaptionLayout.label,
            fixedWeeks: true,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar_fixed_weeks.png'),
      );
    });

    testWidgets('ShadCalendar hideWeekdayNames matches goldens', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar(
            initialMonth: DateTime(2024),
            fromMonth: DateTime(2023),
            toMonth: DateTime(2024, 12),
            captionLayout: ShadCalendarCaptionLayout.label,
            hideWeekdayNames: true,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar_hide_weekday_names.png'),
      );
    });

    testWidgets('ShadCalendar.multiple matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.multiple(
            initialMonth: DateTime(2024),
            numberOfMonths: 2,
            fromMonth: DateTime(2024),
            toMonth: DateTime(2024, 12),
            min: 5,
            max: 10,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar_multiple.png'),
      );
    });

    testWidgets('ShadCalendar.range matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadCalendar.range(
            initialMonth: DateTime(2024),
            numberOfMonths: 2,
            fromMonth: DateTime(2024),
            toMonth: DateTime(2024, 12),
            min: 5,
            max: 10,
          ),
        ),
      );

      expect(
        find.byType(ShadCalendar),
        matchesGoldenFile('goldens/calendar_range.png'),
      );
    });
  });
}
