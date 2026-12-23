import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(
        body: child,
      ),
    );
  }

  group('ShadForm - Dot Notation', () {
    testWidgets('converts dot notation field IDs to nested map by default', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'user.name',
                  initialValue: 'John',
                ),
                ShadInputFormField(
                  id: 'user.email',
                  initialValue: 'john@example.com',
                ),
                ShadInputFormField(
                  id: 'user.age',
                  initialValue: '30',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, const {
        'user': {
          'name': 'John',
          'email': 'john@example.com',
          'age': '30',
        },
      });
    });

    testWidgets('supports initial values with nested structure', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            initialValue: const {
              'user': {
                'name': 'Jane',
                'email': 'jane@example.com',
              },
            },
            child: Column(
              children: [
                ShadInputFormField(id: 'user.name'),
                ShadInputFormField(id: 'user.email'),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, {
        'user': {
          'name': 'Jane',
          'email': 'jane@example.com',
        },
      });
    });

    testWidgets('handles mixed flat and nested field IDs', (tester) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'username',
                  initialValue: 'john_doe',
                ),
                ShadInputFormField(
                  id: 'user.email',
                  initialValue: 'john@example.com',
                ),
                ShadInputFormField(
                  id: 'user.profile.bio',
                  initialValue: 'Developer',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, {
        'username': 'john_doe',
        'user': {
          'email': 'john@example.com',
          'profile': {
            'bio': 'Developer',
          },
        },
      });
    });

    testWidgets('uses custom separator when specified', (tester) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            fieldIdSeparator: '/',
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'user/name',
                  initialValue: 'John',
                ),
                ShadInputFormField(
                  id: 'user/email',
                  initialValue: 'john@example.com',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, {
        'user': {
          'name': 'John',
          'email': 'john@example.com',
        },
      });
    });

    testWidgets('disables dot notation when fieldIdSeparator is null', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            fieldIdSeparator: null,
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'user.name',
                  initialValue: 'John',
                ),
                ShadInputFormField(
                  id: 'user.email',
                  initialValue: 'john@example.com',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      // Should remain as flat keys
      expect(formValue, const {
        'user.name': 'John',
        'user.email': 'john@example.com',
      });
    });

    testWidgets('preserves custom initial values in nested structure', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            initialValue: const {
              'user': {
                'name': 'Initial Name',
                'country': 'Italy', // No field for this
              },
              'custom_field': 'custom_value',
            },
            child: Column(
              children: [
                ShadInputFormField(id: 'user.name'),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, {
        'user': {
          'name': 'Initial Name',
          'country': 'Italy', // Preserved from initial value
        },
        'custom_field': 'custom_value',
      });
    });

    testWidgets('handles deeply nested dot notation', (tester) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'company.department.team.member.name',
                  initialValue: 'Alice',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, const {
        'company': {
          'department': {
            'team': {
              'member': {
                'name': 'Alice',
              },
            },
          },
        },
      });
    });

    testWidgets('updates nested values correctly', (tester) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'user.name',
                  initialValue: 'John',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Update the value
      formKey.currentState!.setFieldValue('user.name', 'Jane');
      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, {
        'user': {
          'name': 'Jane',
        },
      });
    });

    testWidgets('works with different form field types', (tester) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'user.name',
                  initialValue: 'John',
                ),
                ShadCheckboxFormField(
                  id: 'user.active',
                  initialValue: true,
                  label: const Text('Active'),
                ),
                ShadSwitchFormField(
                  id: 'user.verified',
                  initialValue: false,
                  label: const Text('Verified'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, {
        'user': {
          'name': 'John',
          'active': true,
          'verified': false,
        },
      });
    });
  });

  testWidgets('renders and clears validation errors for each editable', (
    tester,
  ) async {
    final formKey = GlobalKey<ShadFormState>();
    const titleId = 'form-title-editor';
    const notesId = 'form-notes-editor';
    const titleLabel = 'Title';
    const notesLabel = 'Details';
    const titleError = 'A title is required';
    const notesError = 'Add some details';
    const title = 'Draft';
    const notes = 'Line one\nLine two';
    final titleField = find.byType(ShadInputFormField);
    final notesField = find.byType(ShadTextareaFormField);

    Finder editableIn(Finder field) => find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    Finder errorIn(Finder field, String message) => find.descendant(
      of: field,
      matching: find.text(message),
    );

    void checkEditable(Finder field, String id, String label, String value) {
      final node = find.semantics
          .byPredicate((node) => node.identifier == id)
          .evaluate()
          .single;
      expect(node.isMergedIntoParent, isFalse);
      expect(node, same(tester.getSemantics(editableIn(field))));
      expect(node.label, label);
      expect(node.value, value);
      expect(node.flagsCollection.isTextField, isTrue);
    }

    await tester.pumpWidget(
      createTestWidget(
        ShadForm(
          key: formKey,
          child: Column(
            children: [
              ShadInputFormField(
                id: 'draft.title',
                identifier: titleId,
                semanticLabel: titleLabel,
                validator: (value) => value.isEmpty ? titleError : null,
              ),
              ShadTextareaFormField(
                id: 'draft.notes',
                identifier: notesId,
                semanticLabel: notesLabel,
                validator: (value) => value.isEmpty ? notesError : null,
              ),
            ],
          ),
        ),
      ),
    );

    final form = formKey.currentState!;
    expect(find.text(titleError), findsNothing);
    expect(find.text(notesError), findsNothing);
    expect(form.validate(focusOnInvalid: false), isFalse);
    await tester.pumpAndSettle();
    expect(errorIn(titleField, titleError), findsOneWidget);
    expect(errorIn(notesField, notesError), findsOneWidget);
    expect(find.text(titleError), findsOneWidget);
    expect(find.text(notesError), findsOneWidget);
    checkEditable(titleField, titleId, titleLabel, '');
    checkEditable(notesField, notesId, notesLabel, '');

    await tester.tap(find.bySemanticsIdentifier(titleId));
    await tester.pump();
    final titleEditor = tester.widget<EditableText>(editableIn(titleField));
    expect(titleEditor.focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText(title);
    await tester.pumpAndSettle();
    expect(find.text(titleError), findsNothing);
    expect(errorIn(notesField, notesError), findsOneWidget);
    checkEditable(titleField, titleId, titleLabel, title);
    checkEditable(notesField, notesId, notesLabel, '');
    expect(form.validate(focusOnInvalid: false), isFalse);

    await tester.tap(find.bySemanticsIdentifier(notesId));
    await tester.pump();
    final notesEditor = tester.widget<EditableText>(editableIn(notesField));
    expect(notesEditor.focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText(notes);
    await tester.pumpAndSettle();
    expect(form.validate(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text(titleError), findsNothing);
    expect(find.text(notesError), findsNothing);
    checkEditable(titleField, titleId, titleLabel, title);
    checkEditable(notesField, notesId, notesLabel, notes);
    expect(form.value, {
      'draft': {'title': title, 'notes': notes},
    });
  });

  group('ShadForm - onChanged', () {
    testWidgets(
      'fires with new value already present in formKey.currentState!.value',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();
        var seenValue = <String, dynamic>{};

        await tester.pumpWidget(
          createTestWidget(
            ShadForm(
              key: formKey,
              onChanged: () {
                seenValue = Map<String, dynamic>.from(
                  formKey.currentState!.value,
                );
              },
              child: ShadInputFormField(id: 'username'),
            ),
          ),
        );

        await tester.pumpAndSettle();

        final node = tester.getSemantics(find.byType(EditableText));
        expect(node.identifier, isEmpty);
        expect(node.label, isEmpty);
        await tester.enterText(find.byType(ShadInput), 'hello');
        await tester.pumpAndSettle();

        expect(seenValue['username'], 'hello');
      },
    );
  });

  group('ShadForm - Value Transformers with Dot Notation', () {
    testWidgets('applies transformers to nested values', (tester) async {
      final formKey = GlobalKey<ShadFormState>();

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            initialValue: const {
              'user': {
                'age': '30',
              },
            },
            child: Column(
              children: [
                ShadInputFormField(
                  id: 'user.age',
                  toValueTransformer: (value) => value,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final formValue = formKey.currentState!.value;

      expect(formValue, const {
        'user': {
          'age': '30',
        },
      });
    });
  });

  group('ShadForm - Internal Ids', () {
    // Regression for #707: ids from UniqueKey().toString() had only 2^20
    // possible values, so 2^20 + 1 of them must contain a duplicate.
    test('generated ids are unique', () {
      const n = (1 << 20) + 1;
      final ids = <String>{
        for (var i = 0; i < n; i++)
          ShadFormBuilderFieldState<ShadFormBuilderField<String>, String>()
              .internalId,
      };
      expect(ids.length, n);
    });

    test('explicit ids cannot use the generated id prefix', () {
      expect(
        () => ShadFormBuilderField<String>(
          id: '__shad_field_0',
          builder: (_) => const SizedBox.shrink(),
        ),
        throwsArgumentError,
      );
    });

    test('non-reserved explicit ids and no id do not throw', () {
      expect(
        () => ShadFormBuilderField<String>(
          id: 'shad_field_0',
          builder: (_) => const SizedBox.shrink(),
        ),
        returnsNormally,
      );
      expect(
        () => ShadFormBuilderField<String>(
          builder: (_) => const SizedBox.shrink(),
        ),
        returnsNormally,
      );
    });
  });
}
