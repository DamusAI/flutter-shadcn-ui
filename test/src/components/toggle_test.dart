import 'dart:ui' show CheckedState, SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(body: Center(child: child)),
    );
  }

  ShadDecoration toggleDecoration(WidgetTester tester) {
    return tester
        .widget<ShadDecorator>(
          find.descendant(
            of: find.byType(ShadToggle),
            matching: find.byType(ShadDecorator),
          ),
        )
        .decoration!;
  }

  group('ShadToggle', () {
    testWidgets('identified toggles expose state on the real receiver', (
      tester,
    ) async {
      var pressed = false;
      var disabledChanges = 0;
      final changes = <bool>[];
      await tester.pumpWidget(
        createTestWidget(
          StatefulBuilder(
            builder: (context, setState) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShadToggle(
                  identifier: 'bold',
                  semanticLabel: 'Bold formatting',
                  value: pressed,
                  onChanged: (next) {
                    changes.add(next);
                    setState(() => pressed = next);
                  },
                  child: const Text('B'),
                ),
                ShadToggle.raw(
                  variant: ShadToggleVariant.primary,
                  identifier: 'disabled',
                  semanticLabel: 'Disabled formatting',
                  value: true,
                  enabled: false,
                  onChanged: (_) => disabledChanges++,
                ),
                const ShadToggle.outline(
                  identifier: 'no-callback',
                  semanticLabel: 'Read-only formatting',
                  value: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      void checkToggle(
        String id,
        String label, {
        required bool value,
        required bool enabled,
      }) {
        final receiver = find.bySemanticsIdentifier(id);
        final semantics = find.semantics.byPredicate(
          (node) => node.identifier == id,
        );
        final node = semantics.evaluate().single;
        expect(tester.widget<Semantics>(receiver).properties.label, label);
        expect(node.isMergedIntoParent, isFalse);
        expect(node.label, label);
        expect(node.rect.size, tester.getSize(receiver));
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isToggled.toBoolOrNull(), value);
        expect(node.flagsCollection.isChecked, CheckedState.none);
        expect(node.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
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
      }

      checkToggle('bold', 'Bold formatting', value: false, enabled: true);
      for (final next in [true, false]) {
        await tester.tap(find.bySemanticsIdentifier('bold'));
        await tester.pumpAndSettle();
        checkToggle('bold', 'Bold formatting', value: next, enabled: true);
      }
      final disabled = find.bySemanticsIdentifier('disabled');
      final hit = tester.hitTestOnBinding(tester.getCenter(disabled));
      expect(
        hit.path.map((entry) => entry.target),
        contains(tester.renderObject(disabled)),
      );
      await tester.tap(disabled);
      await tester.tap(find.bySemanticsIdentifier('no-callback'));
      await tester.pumpAndSettle();
      checkToggle(
        'disabled',
        'Disabled formatting',
        value: true,
        enabled: false,
      );
      checkToggle(
        'no-callback',
        'Read-only formatting',
        value: false,
        enabled: true,
      );
      expect(changes, [true, false]);
      expect(disabledChanges, 0);
    });

    testWidgets('calls onChanged with the opposite value when tapped', (
      tester,
    ) async {
      var value = false;
      await tester.pumpWidget(
        createTestWidget(
          StatefulBuilder(
            builder: (context, setState) => ShadToggle(
              value: value,
              onChanged: (v) => setState(() => value = v),
              child: const Text('Bold'),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(ShadToggle));
      await tester.pump();
      expect(value, isTrue);

      await tester.tap(find.byType(ShadToggle));
      await tester.pump();
      expect(value, isFalse);
    });

    testWidgets('does not call onChanged when disabled', (tester) async {
      var called = false;
      await tester.pumpWidget(
        createTestWidget(
          ShadToggle(
            value: false,
            enabled: false,
            onChanged: (_) => called = true,
            child: const Text('Bold'),
          ),
        ),
      );

      await tester.tap(find.byType(ShadToggle), warnIfMissed: false);
      await tester.pump();
      expect(called, isFalse);
    });

    testWidgets('toggles with Space and Enter when focused', (tester) async {
      var value = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        createTestWidget(
          StatefulBuilder(
            builder: (context, setState) => ShadToggle(
              value: value,
              focusNode: focusNode,
              onChanged: (v) => setState(() => value = v),
              child: const Text('Bold'),
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(value, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(value, isFalse);
    });

    testWidgets('uses the accent colors when pressed', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadToggle(value: true, child: Text('Bold')),
        ),
      );

      final colorScheme = ShadTheme.of(
        tester.element(find.byType(ShadToggle)),
      ).colorScheme;
      expect(toggleDecoration(tester).color, colorScheme.accent);
      expect(
        DefaultTextStyle.of(tester.element(find.text('Bold'))).style.color,
        colorScheme.accentForeground,
      );
    });

    testWidgets('is transparent when not pressed', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadToggle(value: false, child: Text('Bold')),
        ),
      );

      expect(toggleDecoration(tester).color, const Color(0x00000000));
    });

    testWidgets('has the height of its size and is at least square', (
      tester,
    ) async {
      for (final (size, height) in [
        (ShadButtonSize.sm, 32.0),
        (ShadButtonSize.regular, 36.0),
        (ShadButtonSize.lg, 40.0),
      ]) {
        await tester.pumpWidget(
          createTestWidget(
            ShadToggle(
              value: false,
              size: size,
              child: const Icon(LucideIcons.bold),
            ),
          ),
        );

        final rect = tester.getSize(find.byType(ShadToggle));
        expect(rect.height, height, reason: '$size');
        expect(rect.width, height, reason: '$size');
      }
    });

    testWidgets('uses the width of the sizes theme', (tester) async {
      await tester.pumpWidget(
        ShadApp(
          theme: ShadThemeData(
            brightness: Brightness.light,
            colorScheme: const ShadSlateColorScheme.light(),
            toggleSizesTheme: const ShadButtonSizesTheme(
              regular: ShadButtonSizeTheme(
                height: 36,
                width: 80,
                padding: EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ),
          home: const Scaffold(
            body: Center(
              child: ShadToggle(value: false, child: Icon(LucideIcons.bold)),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(ShadToggle)).width, 80);
    });

    testWidgets('outline variant has a border', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadToggle.outline(value: false, child: Text('Bold')),
        ),
      );

      final colorScheme = ShadTheme.of(
        tester.element(find.byType(ShadToggle)),
      ).colorScheme;
      final border = toggleDecoration(tester).border!;
      expect(border.left?.width, 1);
      expect(border.left?.color, colorScheme.input);
    });

    testWidgets('exposes the toggled state to semantics', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          createTestWidget(
            ShadToggle(
              value: true,
              onChanged: (_) {},
              child: const Text('Bold'),
            ),
          ),
        );

        final node = tester.getSemantics(find.byType(ShadToggle));
        expect(node.identifier, isEmpty);
        expect(
          node,
          matchesSemantics(
            label: 'Bold',
            isButton: true,
            hasToggledState: true,
            isToggled: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Text only: no icon font is loaded in tests, so icons render as
              // fallback glyphs that differ between machines.
              ShadToggle(value: false, child: Text('B')),
              ShadToggle(value: true, child: Text('I')),
              ShadToggle.outline(value: false, child: Text('Bookmark')),
              ShadToggle.outline(value: true, child: Text('Bookmark')),
            ],
          ),
        ),
      );

      await expectLater(
        find.byType(Row).first,
        matchesGoldenFile('goldens/toggle.png'),
      );
    });
  });
}
