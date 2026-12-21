import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/utils/today_summary.dart';
import 'package:struk_bensin_eceran/widgets/today_summary_cards.dart';

void main() {
  testWidgets('TodaySummaryCards menampilkan tiga ringkasan dengan nilai', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TodaySummaryCards(
              summary: const TodaySummary(
                salesTotal: 70000,
                transactionCount: 2,
                totalDebt: 100000,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Penjualan'), findsOneWidget);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('Total Utang'), findsOneWidget);
    expect(find.text('Rp 70.000'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Rp 100.000'), findsOneWidget);
  });
}