import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/services/database_backup_service.dart';
import 'package:struk_bensin_eceran/widgets/database_backup_restore_section.dart';

void main() {
  testWidgets('menampilkan tombol backup/restore dan konfirmasi ganda',
      (tester) async {
    var backupCalls = 0;
    var restoreCalls = 0;
    final summary = BackupRestoreSummary(
      receipts: 2,
      receiptItems: 3,
      receiptTemplates: 2,
      products: 3,
      imagesRestored: 1,
      imagesMissing: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DatabaseBackupRestoreSection(
            backup: () async {
              backupCalls++;
              return File('backup_struk_test.zip');
            },
            restore: (zipPath) async {
              expect(zipPath, 'backup_struk_test.zip');
              restoreCalls++;
              return summary;
            },
            pickArchive: () async => 'backup_struk_test.zip',
          ),
        ),
      ),
    );

    expect(find.text('Backup Database (ZIP)'), findsOneWidget);
    expect(find.text('Restore Database (ZIP)'), findsOneWidget);

    await tester.tap(find.text('Backup Database (ZIP)'));
    await tester.pumpAndSettle();
    expect(backupCalls, 1);
    expect(find.textContaining('backup_struk_test.zip'), findsOneWidget);

    await tester.tap(find.text('Restore Database (ZIP)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Restore akan MENGGANTI semua data'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Yakin, restore'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Yakin, restore?'));
    await tester.pumpAndSettle();
    expect(restoreCalls, 1);
    expect(find.textContaining('Hasil Restore'), findsOneWidget);
    expect(find.textContaining('2 receipt'), findsOneWidget);
    expect(find.textContaining('3 item'), findsOneWidget);
  });
}