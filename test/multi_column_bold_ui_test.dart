import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/widgets/multi_column_editor_sheet.dart';

void main() {
  Future<List<RowColumn>> saveColumns(
    WidgetTester tester,
    int columnCount,
    List<bool> boldFlags,
  ) async {
    final saved = <List<RowColumn>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MultiColumnEditorSheet(
            columnCount: columnCount,
            onSaved: (columns) => saved.add(columns),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (var index = 0; index < columnCount; index++) {
      expect(
        find.byKey(ValueKey('bold-toggle-$index')),
        findsOneWidget,
        reason: 'toggle Tebal hilang di kolom ${index + 1}',
      );
      await tester.enterText(
        find.byType(TextField).at(index),
        'Teks kolom ${index + 1}',
      );
    }

    for (var index = 0; index < columnCount; index++) {
      if (!boldFlags[index]) continue;
      await tester.ensureVisible(find.byKey(ValueKey('bold-toggle-$index')));
      await tester.tap(find.byKey(ValueKey('bold-toggle-$index')));
      await tester.pump();
    }

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Simpan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(saved, hasLength(1));
    return saved.single;
  }

  testWidgets('toggle Tebal tersimpan per kolom untuk editor 2 kolom',
      (tester) async {
    final columns = await saveColumns(tester, 2, [true, false]);

    expect(columns, hasLength(2));
    expect(columns[0].bold, isTrue);
    expect(columns[1].bold, isFalse);
  });

  testWidgets('toggle Tebal tersimpan per kolom untuk editor 3 kolom',
      (tester) async {
    final columns = await saveColumns(tester, 3, [false, true, false]);

    expect(columns, hasLength(3));
    expect(columns[0].bold, isFalse);
    expect(columns[1].bold, isTrue);
    expect(columns[2].bold, isFalse);
  });
}