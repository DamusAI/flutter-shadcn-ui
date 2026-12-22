import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/form/fields/input.dart';
import 'package:shadcn_ui/src/components/form/form.dart';
import 'package:shadcn_ui/src/components/input.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadInput', () {
    testWidgets('publishes enabled state on the editable semantics node', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(createTestWidget(const ShadInput()));
        final node = tester.getSemantics(find.byType(EditableText));
        expect(node.identifier, isEmpty);
        expect(node.label, isEmpty);
        final enabledData = node.getSemanticsData();
        expect(
          enabledData.flagsCollection.isEnabled.toBoolOrNull(),
          isTrue,
        );

        await tester.pumpWidget(
          createTestWidget(const ShadInput(enabled: false)),
        );
        final disabledData = tester
            .getSemantics(find.byType(EditableText))
            .getSemanticsData();
        expect(
          disabledData.flagsCollection.isEnabled.toBoolOrNull(),
          isFalse,
        );
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets('form input identifies the editable through validation', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      const id = 'name-editor';
      const label = 'Full name';
      final editable = find.byType(EditableText);
      final target = find.bySemanticsIdentifier(id);

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: ShadInputFormField(
              id: 'name',
              identifier: id,
              semanticLabel: label,
              controller: controller,
              onChanged: changes.add,
              validator: (value) => value.isEmpty ? 'Name is required' : null,
            ),
          ),
        ),
      );
      final form = formKey.currentState!;
      expect(form.validate(focusOnInvalid: false), isFalse);
      await tester.pump();
      expect(find.text('Name is required'), findsOneWidget);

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
        expect(flags.isMultiline, isFalse);
        expect(flags.isEnabled.toBoolOrNull(), isTrue);
        expect(flags.isReadOnly, isFalse);
        expect(flags.isFocused.toBoolOrNull(), focused);
      }

      checkEditable('', focused: false);
      await tester.tap(target);
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText('Ada');
      await tester.pump();
      checkEditable('Ada', focused: true);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(controller.selection.start, 0);
      expect(controller.selection.end, 'Ada'.length);
      tester.testTextInput.enterText('Grace');
      await tester.pump();
      expect(form.validate(), isTrue);
      await tester.pump();
      checkEditable('Grace', focused: true);
      expect(controller.text, 'Grace');
      expect(changes, ['Ada', 'Grace']);
      expect(form.value['name'], 'Grace');
      expect(find.text('Name is required'), findsNothing);
    });

    testWidgets('identified disabled and read-only inputs are distinct', (
      tester,
    ) async {
      final changes = <String>[];
      const id = 'sample-editor';
      const value = 'sample';
      for (final disabled in [true, false]) {
        await tester.pumpWidget(
          createTestWidget(
            ShadInput(
              identifier: id,
              semanticLabel: 'Sample',
              initialValue: value,
              enabled: !disabled,
              readOnly: !disabled,
              onChanged: changes.add,
            ),
          ),
        );
        final node = find.semantics
            .byPredicate((node) => node.identifier == id)
            .evaluate()
            .single;
        expect(node.label, 'Sample');
        expect(node.value, value);
        expect(node.flagsCollection.isTextField, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), !disabled);
        expect(node.flagsCollection.isReadOnly, !disabled);

        final editor = tester.widget<EditableText>(find.byType(EditableText));
        await tester.tapAt(tester.getCenter(find.bySemanticsIdentifier(id)));
        await tester.pump();
        expect(editor.focusNode.hasFocus, isFalse);
        expect(editor.controller.text, value);
        expect(changes, isEmpty);
      }
    });

    testWidgets('identifying an obscured input keeps its native masking', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadInput(
            identifier: 'masked-editor',
            semanticLabel: 'Masked sample',
            initialValue: 'sample',
            obscureText: true,
          ),
        ),
      );
      final node = find.semantics
          .byPredicate((node) => node.identifier == 'masked-editor')
          .evaluate()
          .single;
      expect(node.label, 'Masked sample');
      expect(node.flagsCollection.isObscured, isTrue);
      expect(node.value, '••••••');
    });

    testWidgets('ShadInput matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadInput(placeholder: Text('Email')),
        ),
      );

      expect(
        find.byType(ShadInput),
        matchesGoldenFile('goldens/input.png'),
      );
    });
  });
}
