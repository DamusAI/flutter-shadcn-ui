import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/progress.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadProgress', () {
    testWidgets('reads the supplied localized value as the bar advances', (
      tester,
    ) async {
      for (final fraction in [0.25, 0.75]) {
        final label = '${(fraction * 100).round()} pour cent';
        await tester.pumpWidget(
          createTestWidget(
            SizedBox(
              width: 100,
              child: ShadProgress(
                identifier: 'upload-progress',
                semanticsLabel: 'Envoi',
                value: fraction,
                semanticsValue: label,
              ),
            ),
          ),
        );
        final node = find.semantics
            .byPredicate((n) => n.identifier == 'upload-progress')
            .evaluate()
            .single;
        expect(node.label, 'Envoi');
        expect(node.value, label);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
        final fill = find.descendant(
          of: find.byType(ShadDeterminateProgress),
          matching: find.byType(Container),
        );
        expect(tester.getSize(fill).width, 100 * fraction);
      }
    });

    testWidgets('keeps absent and legacy progress metadata unchanged', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const Column(
            children: [
              ShadProgress(
                identifier: 'waiting-progress',
                semanticsLabel: 'Waiting',
              ),
              ShadProgress(
                value: 0.5,
                semanticsLabel: 'Legacy progress',
                semanticsValue: 'Half complete',
              ),
              ShadProgress(value: 0.75),
            ],
          ),
        ),
      );
      final waiting = find.semantics
          .byPredicate((n) => n.identifier == 'waiting-progress')
          .evaluate()
          .single;
      expect(waiting.label, 'Waiting');
      expect(waiting.value, isEmpty);
      expect(
        waiting.getSemanticsData().hasAction(SemanticsAction.tap),
        isFalse,
      );
      final legacy = find.semantics
          .byLabel('Legacy progress')
          .evaluate()
          .single;
      expect(legacy.identifier, isEmpty);
      expect(legacy.value, 'Half complete');
      final last = find.descendant(
        of: find.byType(ShadProgress).last,
        matching: find.byType(Semantics),
      );
      final omitted = tester.widget<Semantics>(last).properties;
      expect(omitted.identifier, isNull);
      expect(omitted.label, isNull);
      expect(omitted.value, isNull);
    });

    testWidgets('ShadProgress indeterminate matches goldens', (tester) async {
      await tester.pumpWidget(createTestWidget(const ShadProgress()));

      expect(
        find.byType(ShadProgress),
        matchesGoldenFile('goldens/progress_indeterminate.png'),
      );
    });

    testWidgets('ShadProgress determinate matches goldens', (tester) async {
      await tester.pumpWidget(createTestWidget(const ShadProgress(value: 0.5)));

      expect(
        find.byType(ShadProgress),
        matchesGoldenFile('goldens/progress_determinate.png'),
      );
    });
  });
}
