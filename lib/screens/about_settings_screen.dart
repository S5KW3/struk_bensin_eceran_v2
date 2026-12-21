import 'package:flutter/material.dart';

import '../services/build_info.dart';
import '../screens/settings_screen.dart';
import 'store_settings_screen.dart';

/// Layar Setelan: info build, preferensi ringkas, dan akses pengaturan lengkap.
class AboutSettingsScreen extends StatefulWidget {
  const AboutSettingsScreen({super.key});

  @override
  State<AboutSettingsScreen> createState() => _AboutSettingsScreenState();
}

class _AboutSettingsScreenState extends State<AboutSettingsScreen> {
  BuildInfo _buildInfo = BuildInfo.fallback;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await BuildInfo.load();
      if (!mounted) return;
      setState(() => _buildInfo = info);
    } catch (_) {
      // Fallback sudah aman untuk tampilan.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Setelan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Tentang',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Struk Bensin Eceran v2 — aplikasi struk digital untuk SPBU '
            'rumahan.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Informasi Build',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  _infoRow('Version', _buildInfo.version),
                  _infoRow('Build', _buildInfo.buildNumber),
                  _infoRow('Commit', _buildInfo.commit.isEmpty ? 'dev' : _buildInfo.commit),
                  _infoRow('Tanggal', _buildInfo.date.isEmpty ? 'local' : _buildInfo.date),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Preferensi',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'Nama toko, alamat, nomor telepon, dan label struk dikelola '
            'di halaman Toko. Printer dipilih di halaman Printer.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => const StoreSettingsScreen()),
                );
              },
              icon: const Icon(Icons.store_outlined),
              label: const Text('Buka Pengaturan Toko'),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Pengaturan Lengkap',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'Halaman ini menampilkan ringkasan dan akses cepat. Tombol di bawah '
            'membuka daftar pengaturan lama yang masih lengkap untuk pemeliharaan.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
                );
              },
              icon: const Icon(Icons.settings),
              label: const Text('Buka Pengaturan Lengkap'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}