import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/alert.dart';
import 'package:shadcn_ui/src/components/button.dart';

void main() {
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(
        body: child,
      ),
    );
  }

  group('ShadAlert', () {
    testWidgets('identifies each message without taking its slot action', (
      tester,
    ) async {
      const title = Text('Service interruption');
      const description = Text('Try again later');
      var presses = 0;
      await tester.pumpWidget(
        createTestWidget(
          Column(
            children: [
              const ShadAlert(
                identifier: 'primary-alert',
                semanticLabel: 'Notice',
                title: title,
                description: description,
              ),
              const ShadAlert.destructive(
                identifier: 'destructive-alert',
                semanticLabel: 'Warning',
                title: title,
                description: description,
              ),
              ShadAlert.raw(
                variant: ShadAlertVariant.primary,
                identifier: 'raw-alert',
                semanticLabel: 'Update',
                title: title,
                description: description,
                trailing: ShadButton(
                  identifier: 'alert-dismiss',
                  semanticLabel: 'Dismiss notice',
                  onPressed: () => presses++,
                  child: const Text('Dismiss'),
                ),
              ),
              const ShadAlert(title: Text('Legacy notice')),
            ],
          ),
        ),
      );

      for (final (id, label) in const [
        ('primary-alert', 'Notice'),
        ('destructive-alert', 'Warning'),
        ('raw-alert', 'Update'),
      ]) {
        final node = find.semantics
            .byPredicate((n) => n.identifier == id)
            .evaluate()
            .single;
        expect(node.label, label);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
        final message = find.bySemanticsIdentifier(id);
        for (final text in [title.data!, description.data!]) {
          expect(
            find.descendant(of: message, matching: find.text(text)),
            findsOneWidget,
          );
        }
      }
      final legacy = find.semantics.byLabel('Legacy notice').evaluate().single;
      expect(legacy.identifier, isEmpty);
      final button = find.semantics.byPredicate(
        (n) => n.identifier == 'alert-dismiss',
      );
      final action = button.evaluate().single;
      expect(action.label, 'Dismiss notice');
      expect(action.flagsCollection.isButton, isTrue);
      expect(action.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(
        find.semantics
            .descendant(
              of: button,
              matching: find.semantics.byAction(SemanticsAction.tap),
              matchRoot: true,
            )
            .evaluate(),
        hasLength(1),
      );
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier('raw-alert'),
          matching: find.bySemanticsIdentifier('alert-dismiss'),
        ),
        findsNothing,
      );
      await tester.tap(find.bySemanticsIdentifier('alert-dismiss'));
      expect(presses, 1);
    });

    testWidgets('renders primary variant correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert(
            title: Text('Primary Alert'),
            description: Text('This is a primary alert'),
            icon: Icon(Icons.info),
          ),
        ),
      );

      // Check if components render
      expect(find.text('Primary Alert'), findsOneWidget);
      expect(find.text('This is a primary alert'), findsOneWidget);
      expect(find.byIcon(Icons.info), findsOneWidget);

      // Check basic layout
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders destructive variant correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert.destructive(
            title: Text('Error Alert'),
            description: Text('This is a destructive alert'),
            icon: Icon(Icons.error),
          ),
        ),
      );

      // Check if components render
      expect(find.text('Error Alert'), findsOneWidget);
      expect(find.text('This is a destructive alert'), findsOneWidget);
      expect(find.byIcon(Icons.error), findsOneWidget);
    });

    testWidgets('renders without icon when not provided', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert(
            title: Text('No Icon Alert'),
            description: Text('This alert has no icon'),
          ),
        ),
      );

      // Check text renders
      expect(find.text('No Icon Alert'), findsOneWidget);
      expect(find.text('This alert has no icon'), findsOneWidget);

      // Check no icon is present
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('applies custom styles correctly', (WidgetTester tester) async {
      const customColor = Colors.red;
      const customPadding = EdgeInsets.all(20);

      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert(
            title: Text('Styled Alert'),
            icon: Icon(Icons.info),
            iconColor: customColor,
            iconPadding: customPadding,
            titleStyle: TextStyle(fontSize: 20),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find the specific ShadAlert widget
      final alertFinder = find.byType(ShadAlert);
      expect(alertFinder, findsOneWidget);

      // Find the IconTheme within the ShadAlert and check its color
      final iconThemeFinder = find.descendant(
        of: alertFinder,
        matching: find.byType(IconTheme),
      );
      expect(iconThemeFinder, findsOneWidget);
      final iconTheme = tester.widget<IconTheme>(iconThemeFinder);
      expect(iconTheme.data.color, customColor);

      // Find the specific padding that wraps the icon
      final paddingFinder = find.ancestor(
        of: find.byIcon(Icons.info),
        matching: find.byType(Padding),
      );
      final padding = tester.widget<Padding>(paddingFinder.first);
      expect(padding.padding, customPadding);

      // Find the DefaultTextStyle within the ShadAlert that styles the title
      final defaultTextStyleFinder = find.descendant(
        of: alertFinder,
        matching: find.byWidgetPredicate(
          (widget) => widget is DefaultTextStyle,
        ),
      );
      expect(defaultTextStyleFinder, findsOneWidget);
      final defaultTextStyle = tester.widget<DefaultTextStyle>(
        defaultTextStyleFinder,
      );
      expect(defaultTextStyle.style.fontSize, 20);
    });

    testWidgets('handles text direction correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert(
            title: Text('RTL Alert'),
            textDirection: TextDirection.rtl,
          ),
        ),
      );

      final row = tester.widget<Row>(find.byType(Row));
      expect(row.textDirection, TextDirection.rtl);
    });

    testWidgets('handles null title and description', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(const ShadAlert(icon: Icon(Icons.info))),
      );

      // Check icon renders
      expect(find.byIcon(Icons.info), findsOneWidget);

      // Check no text widgets are present
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('ShardAlert matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert(
            icon: Icon(LucideIcons.mail),
            title: Text('Title'),
            description: Text('Description'),
          ),
        ),
      );

      expect(
        find.byType(ShadAlert),
        matchesGoldenFile('goldens/alert.png'),
      );
    });

    testWidgets('ShardAlert.destructive matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadAlert.destructive(
            icon: Icon(LucideIcons.mail),
            title: Text('Title'),
            description: Text('Description'),
          ),
        ),
      );

      expect(
        find.byType(ShadAlert),
        matchesGoldenFile('goldens/alert_destructive.png'),
      );
    });
  });
}
