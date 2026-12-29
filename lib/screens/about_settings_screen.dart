import 'package:flutter/material.dart';

import '../services/build_info.dart';
import 'store_settings_screen.dart';

/// Layar Setelan: info build dan preferensi ringkas.
class AboutSettingsScreen extends StatefulWidget {
  const AboutSettingsScreen({super.key, this.buildInfo});

  /// Info build untuk tampilan. Bila null, aplikasi memuat dari PackageInfo.
  final BuildInfo? buildInfo;

  @override
  State<AboutSettingsScreen> createState() => _AboutSettingsScreenState();
}

class _AboutSettingsScreenState extends State<AboutSettingsScreen> {
  BuildInfo _buildInfo = BuildInfo.fallback;

  @override
    void initState() {
      super.initState();
      final provided = widget.buildInfo;
      if (provided != null) {
        _buildInfo = provided;
      } else {
        _load();
      }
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
            'abankPOS — aplikasi struk digital untuk SPBU '
                        'rumahan / kasir umum.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Informasi Build',
                                          style: Theme.of(context).textTheme.titleMedium,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const _BetaChip(),
                                    ],
                                  ),
                                    const SizedBox(height: 12),
                                    _infoRow('Version', _buildInfo.version),
                                    _infoRow('Build', _buildInfo.buildNumber),
                                    _infoRow(
                                      'Commit',
                                      _buildInfo.commit.isEmpty ? 'dev' : _buildInfo.commit,
                                    ),
                                    _infoRow(
                                      'Tanggal',
                                      _buildInfo.date.isEmpty ? 'local' : _buildInfo.date,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Versi Beta — fitur dapat berubah. Laporkan bug ke '
                                      'pengembang.',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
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
                  MaterialPageRoute<void>(
                    builder: (_) => const StoreSettingsScreen(),
                  ),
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
            'Semua fungsi pengaturan sudah tersedia di Beranda → Pengaturan. '
            'Halaman ini hanya ringkasan dan informasi build.',
            style: Theme.of(context).textTheme.bodySmall,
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

  class _BetaChip extends StatelessWidget {
    const _BetaChip();

    @override
    Widget build(BuildContext context) {
      return Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                        'BETA',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
            );
    }
  }
