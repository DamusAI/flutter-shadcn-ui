import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  const slots = [
    ShadInputOTPGroup(children: [ShadInputOTPSlot(), ShadInputOTPSlot()]),
  ];

  group('ShadInputOTP', () {
    testWidgets('reports the group result while the slots handle editing', (
      tester,
    ) async {
      final changes = <String>[];
      Future<void> pumpInput({bool tagged = true}) => tester.pumpWidget(
        createTestWidget(
          ShadInputOTP(
            maxLength: 2,
            identifier: tagged ? 'otp-group' : null,
            semanticLabel: tagged ? 'Synthetic slots' : null,
            onChanged: changes.add,
            children: slots,
          ),
        ),
      );

      await pumpInput();
      final group = find.bySemanticsIdentifier('otp-group');
      expect(group, findsOneWidget);
      final editors = find.descendant(
        of: group,
        matching: find.byType(EditableText),
      );
      expect(editors, findsNWidgets(2));
      final first = tester.widget<EditableText>(editors.first);
      final second = tester.widget<EditableText>(editors.last);
      expect(
        {
          tester.getSemantics(group).id,
          tester.getSemantics(editors.first).id,
          tester.getSemantics(editors.last).id,
        },
        hasLength(3),
      );

      void checkGroup(String value) {
        final node = tester.getSemantics(group);
        expect(node.identifier, 'otp-group');
        expect(node.label, 'Synthetic slots');
        expect(node.value, value);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      }

      checkGroup('  ');
      expect(changes, isEmpty);
      await tester.tap(find.byType(ShadInputOTPSlot).first);
      await tester.pump();
      expect(first.focusNode.hasPrimaryFocus, isTrue);

      tester.testTextInput.enterText('a');
      await tester.pump();
      expect(first.controller.text, 'a');
      expect(second.focusNode.hasPrimaryFocus, isTrue);
      checkGroup('a ');
      expect(changes.last, 'a ');

      tester.testTextInput.enterText('b');
      await tester.pump();
      checkGroup('ab');
      expect(changes.last, 'ab');
      expect(second.focusNode.hasPrimaryFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(second.controller.selection.start, 0);
      expect(second.controller.selection.end, 1);
      tester.testTextInput.enterText('c');
      await tester.pump();
      expect(second.controller.text, 'c');
      checkGroup('ac');
      expect(changes.last, 'ac');

      tester.testTextInput.enterText('');
      await tester.pump();
      expect(first.focusNode.hasPrimaryFocus, isTrue);
      checkGroup('a ');
      tester.testTextInput.enterText('');
      await tester.pump();
      checkGroup('  ');
      expect(changes.last, '  ');

      await pumpInput(tagged: false);
      expect(group, findsNothing);
      expect(find.bySemanticsLabel('Synthetic slots'), findsNothing);
      final legacyEditor = tester.widget<EditableText>(
        find.byType(EditableText).first,
      );
      expect(legacyEditor.controller, same(first.controller));
      expect(legacyEditor.focusNode, same(first.focusNode));
    });

    testWidgets('forwards disabled group metadata separately from form id', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();
      final changes = <String>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: ShadInputOTPFormField(
              id: 'otp-model',
              maxLength: 2,
              initialValue: 'd',
              enabled: false,
              identifier: 'otp-disabled',
              semanticLabel: 'Disabled synthetic slots',
              onChanged: changes.add,
              children: slots,
            ),
          ),
        ),
      );
      final group = find.bySemanticsIdentifier('otp-disabled');
      expect(group, findsOneWidget);
      expect(find.bySemanticsIdentifier('otp-model'), findsNothing);
      final node = tester.getSemantics(group);
      expect(node.identifier, 'otp-disabled');
      expect(node.label, 'Disabled synthetic slots');
      expect(node.value, 'd ');
      expect(node.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
      final first = tester.widget<EditableText>(
        find.byType(EditableText).first,
      );
      final point = tester.getCenter(find.byType(ShadInputOTPSlot).first);
      expect(
        tester.hitTestOnBinding(point).path.map((entry) => entry.target),
        contains(tester.renderObject(group)),
      );
      await tester.tapAt(point);
      await tester.pump();
      expect(first.focusNode.hasFocus, isFalse);
      expect(first.controller.text, 'd');
      expect(tester.getSemantics(group).value, 'd ');
      expect(formKey.currentState!.value, {'otp-model': 'd'});
      expect(changes, isEmpty);
    });

    testWidgets('ShadInputOTP matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const RepaintBoundary(
            child: ShadInputOTP(
              maxLength: 6,
              children: [
                ShadInputOTPGroup(
                  children: [
                    ShadInputOTPSlot(),
                    ShadInputOTPSlot(),
                    ShadInputOTPSlot(),
                  ],
                ),
                Icon(LucideIcons.dot),
                ShadInputOTPGroup(
                  children: [
                    ShadInputOTPSlot(),
                    ShadInputOTPSlot(),
                    ShadInputOTPSlot(),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.byType(ShadInputOTP),
        matchesGoldenFile('goldens/input_otp.png'),
      );
    });
  });
}
