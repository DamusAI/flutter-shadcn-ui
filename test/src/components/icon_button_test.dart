import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/icon_button.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadIconButton', () {
    testWidgets('all constructors label the delegated button receiver', (
      tester,
    ) async {
      final presses = <String>[];
      const constructors =
          <
            String,
            ShadIconButton Function({
              required String identifier,
              required String semanticLabel,
              required VoidCallback onPressed,
              required Widget icon,
            })
          >{
            'primary': ShadIconButton.new,
            'destructive': ShadIconButton.destructive,
            'outline': ShadIconButton.outline,
            'secondary': ShadIconButton.secondary,
            'ghost': ShadIconButton.ghost,
          };
      const icon = Icon(Icons.add, semanticLabel: 'Decorative plus');
      await tester.pumpWidget(
        createTestWidget(
          Column(
            children: [
              for (final entry in constructors.entries)
                entry.value(
                  identifier: entry.key,
                  semanticLabel: 'Add item',
                  icon: icon,
                  onPressed: () => presses.add(entry.key),
                ),
              ShadIconButton.raw(
                variant: ShadButtonVariant.primary,
                identifier: 'raw',
                semanticLabel: 'Add item',
                icon: icon,
                onPressed: () => presses.add('raw'),
              ),
              ShadIconButton.outline(
                identifier: 'disabled',
                semanticLabel: 'Add item',
                icon: icon,
                enabled: false,
                onPressed: () => presses.add('disabled'),
              ),
            ],
          ),
        ),
      );

      for (final id in [...constructors.keys, 'raw', 'disabled']) {
        final button = find.semantics.byPredicate(
          (node) => node.identifier == id,
        );
        final node = button.evaluate().single;
        final receiver = find.bySemanticsIdentifier(id);
        expect(tester.getSemantics(receiver), same(node));
        expect(node.label, 'Add item');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), id != 'disabled');
        expect(
          find.semantics
              .descendant(
                of: button,
                matching: find.semantics.byAction(SemanticsAction.tap),
                matchRoot: true,
              )
              .evaluate(),
          hasLength(id == 'disabled' ? 0 : 1),
        );
        expect(node.rect.size, tester.getSize(receiver));
        await tester.tap(receiver);
      }
      expect(presses, [...constructors.keys, 'raw']);
      expect(find.semantics.byLabel('Decorative plus').evaluate(), isEmpty);
    });

    testWidgets('without metadata, the icon supplies its accessible name', (
      tester,
    ) async {
      var pressed = false;
      await tester.pumpWidget(
        createTestWidget(
          ShadIconButton(
            icon: const Icon(Icons.add, semanticLabel: 'Add item'),
            onPressed: () => pressed = true,
          ),
        ),
      );
      final button = find.semantics.byPredicate(
        (node) => node.flagsCollection.isButton,
      );
      expect(button.evaluate().single.identifier, isEmpty);
      expect(find.semantics.byLabel('Add item').evaluate(), hasLength(1));
      await tester.tap(find.byType(ShadIconButton));
      expect(pressed, isTrue);
    });

    testWidgets('ShadIconButton matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadIconButton(
            icon: Icon(Icons.add),
          ),
        ),
      );

      expect(
        find.byType(ShadIconButton),
        matchesGoldenFile('goldens/icon_button.png'),
      );
    });

    testWidgets('ShadIconButton.destructive matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadIconButton.destructive(
            icon: Icon(Icons.add),
          ),
        ),
      );

      expect(
        find.byType(ShadIconButton),
        matchesGoldenFile('goldens/icon_button_destructive.png'),
      );
    });

    testWidgets('ShadIconButton.outline matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadIconButton.outline(
            icon: Icon(Icons.add),
          ),
        ),
      );

      expect(
        find.byType(ShadIconButton),
        matchesGoldenFile('goldens/icon_button_outline.png'),
      );
    });
    testWidgets('ShadIconButton.secondary matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadIconButton.secondary(
            icon: Icon(Icons.add),
          ),
        ),
      );

      expect(
        find.byType(ShadIconButton),
        matchesGoldenFile('goldens/icon_button_secondary.png'),
      );
    });

    testWidgets('ShadIconButton.ghost matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadIconButton.ghost(
            icon: Icon(Icons.add),
          ),
        ),
      );

      expect(
        find.byType(ShadIconButton),
        matchesGoldenFile('goldens/icon_button_ghost.png'),
      );
    });

    testWidgets('ShadIconButton.iconSize updates icon size', (tester) async {
      const customIconSize = 10.0;
      await tester.pumpWidget(
        createTestWidget(
          const ShadIconButton(
            icon: Icon(Icons.add),
            iconSize: customIconSize,
          ),
        ),
      );

      final iconSize = tester.getSize(find.byType(Icon));
      expect(iconSize, const Size.square(customIconSize));
    });
  });
}
