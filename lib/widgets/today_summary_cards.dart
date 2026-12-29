import 'package:flutter/material.dart';

import '../utils/format.dart';
import '../utils/today_summary.dart';

/// Tiga kartu ringkasan hari ini. Kartu hanya informatif.
class TodaySummaryCards extends StatelessWidget {
  const TodaySummaryCards({super.key, required this.summary});

  final TodaySummary summary;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisExtent: 76,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 3,
      itemBuilder: (context, index) {
        final cards = <Widget>[
          _SummaryCard(
            label: 'Penjualan',
            value: formatRupiah(summary.salesTotal),
            icon: Icons.attach_money,
          ),
          _SummaryCard(
            label: 'Transaksi',
            value: '${summary.transactionCount}',
            icon: Icons.receipt_long,
          ),
          _SummaryCard(
            label: 'Total Utang',
            value: formatRupiah(summary.totalDebt),
            icon: Icons.account_balance_wallet,
          ),
        ];
        return cards[index];
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.primary),
      ),
      child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: scheme.onPrimaryContainer),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
    );
  }
}