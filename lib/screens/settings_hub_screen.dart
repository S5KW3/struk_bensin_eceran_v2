import 'package:flutter/material.dart';

import '../data/database_helper.dart';
import '../services/debt_repository.dart';
import 'about_settings_screen.dart';
import 'database_settings_screen.dart';
import 'debt_list_screen.dart';
import 'printer_settings_screen.dart';
import 'product_settings_screen.dart';
import 'receipt_number_screen.dart';
import 'store_settings_screen.dart';
import 'template_settings_screen.dart';

enum SettingsHubTarget {
  product,
  store,
  printer,
  templates,
  database,
  debts,
  receiptNumber,
  settings,
}

/// Hub Pengaturan: grid dua kolom dengan delapan pintu layar.
class SettingsHubScreen extends StatelessWidget {
  const SettingsHubScreen({super.key, this.onOpen});

  /// Callback opsional untuk pengujian. Bila null, hub menavigasi ke layar
  /// yang benar menggunakan database helper aplikasi.
  final void Function(SettingsHubTarget target)? onOpen;

  Future<void> _open(BuildContext context, SettingsHubTarget target) async {
    final navigator = Navigator.of(context);
    switch (target) {
      case SettingsHubTarget.product:
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => ProductSettingsScreen(
              database: DatabaseHelper.instance.database,
            ),
          ),
        );
      case SettingsHubTarget.store:
        await navigator.push<void>(
          MaterialPageRoute<void>(builder: (_) => const StoreSettingsScreen()),
        );
      case SettingsHubTarget.printer:
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const PrinterSettingsScreen(),
          ),
        );
      case SettingsHubTarget.templates:
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const TemplateSettingsScreen(),
          ),
        );
      case SettingsHubTarget.database:
        await navigator.push<void>(
          MaterialPageRoute<void>(builder: (_) => const DatabaseSettingsScreen()),
        );
      case SettingsHubTarget.debts:
        final db = await DatabaseHelper.instance.database;
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => DebtListScreen(repository: DebtRepository(db)),
          ),
        );
      case SettingsHubTarget.receiptNumber:
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const ReceiptNumberScreen(),
          ),
        );
      case SettingsHubTarget.settings:
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const AboutSettingsScreen(),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 148,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 8,
          itemBuilder: (context, index) {
            final cards = <Widget>[
              _HubCard(
                label: 'Produk',
                icon: Icons.local_offer_outlined,
                description: 'Produk aktif',
                onTap: () => _tap(context, SettingsHubTarget.product),
              ),
              _HubCard(
                label: 'Toko',
                icon: Icons.store,
                description: 'Header dan label struk',
                onTap: () => _tap(context, SettingsHubTarget.store),
              ),
              _HubCard(
                label: 'Printer',
                icon: Icons.print,
                description: 'Printer Bluetooth',
                onTap: () => _tap(context, SettingsHubTarget.printer),
              ),
              _HubCard(
                label: 'Template Struk',
                icon: Icons.receipt_long,
                description: 'Kelola, ekspor/impor, cetak contoh',
                onTap: () => _tap(context, SettingsHubTarget.templates),
              ),
              _HubCard(
                label: 'Database',
                icon: Icons.backup,
                description: 'Backup/restore ZIP dan CSV',
                onTap: () => _tap(context, SettingsHubTarget.database),
              ),
              _HubCard(
                label: 'Daftar Utang',
                icon: Icons.account_balance_wallet,
                description: 'Transaksi belum lunas',
                onTap: () => _tap(context, SettingsHubTarget.debts),
              ),
              _HubCard(
                label: 'Nomor Resi',
                icon: Icons.sort,
                description: 'Reset harian/bulanan nomor resi',
                onTap: () => _tap(context, SettingsHubTarget.receiptNumber),
              ),
              _HubCard(
                label: 'Setelan',
                icon: Icons.settings,
                description: 'Info build dan preferensi',
                onTap: () => _tap(context, SettingsHubTarget.settings),
              ),
            ];
            return cards[index];
          },
        ),
      ),
    );
  }

  void _tap(BuildContext context, SettingsHubTarget target) {
    final callback = onOpen;
    if (callback != null) {
      callback(target);
      return;
    }
    _open(context, target);
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.label,
    required this.icon,
    required this.description,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const mint = Color(0xFFE6F4EA);
    const green = Color(0xFF2E7D32);
    return Card(
      margin: EdgeInsets.zero,
      color: mint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: green, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: green, size: 28),
              const Spacer(),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF1B5E20),
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF2E5D34),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}