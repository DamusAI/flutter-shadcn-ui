import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/switch.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadSwitch', () {
    testWidgets('identified switches report state and handle taps', (
      tester,
    ) async {
      var value = false;
      var enabled = true;
      var changes = 0;
      var disabledChanges = 0;

      Future<void> pumpSwitches() async {
        await tester.pumpWidget(
          createTestWidget(
            Column(
              children: [
                ShadSwitch(
                  identifier: 'switch-active',
                  semanticLabel: value ? 'Mute alerts' : 'Unmute alerts',
                  value: value,
                  enabled: enabled,
                  // Match the track width so the centre falls in the gap.
                  label: const SizedBox(width: 44, child: Text('Wi-Fi')),
                  onChanged: (next) {
                    value = next;
                    changes++;
                  },
                ),
                ShadSwitch(
                  identifier: 'switch-disabled',
                  value: false,
                  enabled: false,
                  onChanged: (_) => disabledChanges++,
                ),
                const ShadSwitch(identifier: 'switch-no-callback', value: true),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      void checkSwitch(
        String identifier, {
        required bool toggled,
        required bool enabled,
        required bool tappable,
        String? label,
      }) {
        final node = find.semantics
            .byPredicate(
              (node) => node.identifier == identifier,
              describeMatch: (_) => 'switch $identifier',
            )
            .evaluate()
            .single;
        expect(node.flagsCollection.isToggled.toBoolOrNull(), toggled);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          tappable,
        );
        if (label != null) expect(node.label, label);
      }

      await pumpSwitches();
      checkSwitch(
        'switch-active',
        toggled: false,
        enabled: true,
        tappable: true,
        label: 'Unmute alerts',
      );
      checkSwitch(
        'switch-disabled',
        toggled: false,
        enabled: false,
        tappable: false,
        label: '',
      );
      checkSwitch(
        'switch-no-callback',
        toggled: true,
        enabled: true,
        tappable: false,
      );
      final active = find.bySemanticsIdentifier('switch-active');
      final bounds = tester.getRect(active);
      expect(bounds.contains(tester.getCenter(find.text('Wi-Fi'))), isTrue);
      final receiver = find.descendant(
        of: active,
        matching: find.byType(GestureDetector),
      );
      final hit = tester.hitTestOnBinding(bounds.center);
      await tester.tap(active);
      expect(changes, 1);
      expect(
        hit.path.map((entry) => entry.target),
        containsAll([
          tester.renderObject(active),
          tester.renderObject(receiver),
        ]),
      );
      await tester.tap(find.bySemanticsIdentifier('switch-disabled'));
      await tester.tap(find.bySemanticsIdentifier('switch-no-callback'));
      await pumpSwitches();
      expect(changes, 1);
      expect(disabledChanges, 0);
      checkSwitch(
        'switch-active',
        toggled: true,
        enabled: true,
        tappable: true,
        label: 'Mute alerts',
      );

      enabled = false;
      await pumpSwitches();
      await tester.tap(active);
      expect(changes, 1);
      checkSwitch(
        'switch-active',
        toggled: true,
        enabled: false,
        tappable: false,
        label: 'Mute alerts',
      );
    });

    testWidgets('switch without metadata keeps its label and toggled state', (
      tester,
    ) async {
      final changes = <bool>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadSwitch(
            value: true,
            label: const Text('Visible label'),
            onChanged: changes.add,
          ),
        ),
      );

      final label = find.semantics.byLabel('Visible label').evaluate().single;
      expect(label.identifier, isEmpty);
      final toggle = find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isToggled.toBoolOrNull() == true,
            describeMatch: (_) => 'toggled switch',
          )
          .evaluate()
          .single;
      expect(toggle.identifier, isEmpty);
      await tester.tap(find.text('Visible label'));
      expect(changes, [false]);
    });

    testWidgets('ShadSwitch true matches goldens', (tester) async {
      await tester.pumpWidget(createTestWidget(const ShadSwitch(value: true)));

      expect(
        find.byType(ShadSwitch),
        matchesGoldenFile('goldens/switch_on.png'),
      );
    });

    testWidgets('ShadSwitch false matches goldens', (tester) async {
      await tester.pumpWidget(createTestWidget(const ShadSwitch(value: false)));

      expect(
        find.byType(ShadSwitch),
        matchesGoldenFile('goldens/switch_off.png'),
      );
    });
  });
}
