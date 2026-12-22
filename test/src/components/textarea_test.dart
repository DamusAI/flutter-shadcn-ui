import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/form/fields/textarea.dart';
import 'package:shadcn_ui/src/components/form/form.dart';
import 'package:shadcn_ui/src/components/textarea.dart';

void main() {
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadTextarea', () {
    testWidgets('form textarea keeps the identified multiline editor', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final edits = <String>[];
      const id = 'notes-editor';
      const label = 'Notes';
      const first = 'A😀\nsecond line';
      const replacement = 'New\nnotes';
      final editable = find.byType(EditableText);

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: ShadTextareaFormField(
              id: 'notes',
              identifier: id,
              semanticLabel: label,
              controller: controller,
              onChanged: edits.add,
            ),
          ),
        ),
      );

      void checkEditable(String value, {required bool focused}) {
        final node = find.semantics
            .byPredicate((node) => node.identifier == id)
            .evaluate()
            .single;
        expect(node.isMergedIntoParent, isFalse);
        expect(node, same(tester.getSemantics(editable)));
        expect(node.label, label);
        expect(node.value, value);
        final flags = node.flagsCollection;
        expect(flags.isTextField, isTrue);
        expect(flags.isMultiline, isTrue);
        expect(flags.isEnabled.toBoolOrNull(), isTrue);
        expect(flags.isReadOnly, isFalse);
        expect(flags.isFocused.toBoolOrNull(), focused);
      }

      checkEditable('', focused: false);
      await tester.tap(find.bySemanticsIdentifier(id));
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText(first);
      await tester.pump();
      checkEditable(first, focused: true);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(controller.selection.start, 0);
      expect(controller.selection.end, first.length);
      tester.testTextInput.enterText(replacement);
      await tester.pump();
      checkEditable(replacement, focused: true);
      expect(controller.text, replacement);
      expect(edits, [first, replacement]);
      expect(formKey.currentState!.value['notes'], replacement);
    });

    testWidgets('ShadTextarea matches golden', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadTextarea(
            placeholder: Text('Enter your message'),
          ),
        ),
      );

      expect(
        find.byType(ShadTextarea),
        matchesGoldenFile('goldens/textarea.png'),
      );
    });
  });
}
