import 'package:flutter/material.dart';

import '../data/database_helper.dart';

/// Layar Nomor Resi: menampilkan nomor urut terakhir.
class ReceiptNumberScreen extends StatelessWidget {
  const ReceiptNumberScreen({super.key});

  Future<String> _loadLastNumber() async {
    final db = DatabaseHelper.instance;
    return db.lastReceiptNumber();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nomor Resi')),
      body: FutureBuilder<String>(
        future: _loadLastNumber(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Gagal membaca nomor resi: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final lastNumber = snapshot.data ?? '000000';
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.sort, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Nomor Terakhir',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lastNumber,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Nomor berikutnya diisi otomatis setelah transaksi '
                    'disimpan. Nomor dapat diubah manual di formulir.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}