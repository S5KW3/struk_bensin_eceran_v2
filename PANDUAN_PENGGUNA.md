# abankPOS — Panduan Pengguna

## Tentang Versi Beta

Ini adalah versi Beta dari aplikasi. Fitur dapat berubah, ditambah,
atau dihapus sewaktu-waktu tanpa pemberitahuan. Data Anda tetap aman
— transaksi, utang, cicilan, dan pengaturan disimpan di database
perangkat dan tidak hilang oleh perubahan versi. Sebelum update,
disarankan backup via Database → Backup Database (ZIP). Jika menemukan
bug atau punya saran, sampaikan ke pengembang.

## Backup/Restore

Gunakan **Database → Backup & Restore Database** (atau Pengaturan → Backup & Restore) untuk membuat dan memulihkan ZIP.

- Backup memuat transaksi, produk, template, logo toko, pengaturan, dan **label struk** (`label_pump`, `label_operator`, `label_vehicle`) di file `labels.json`.
- Restore di perangkat baru mengembalikan data tersebut, termasuk label kustom; label tidak lagi tinggal di perangkat asal.
- Backup lama tanpa `labels.json` tetap bisa direstore. Jika format lama masih menyimpan label di `data.json`, label itu dipulihkan; jika tidak ada label, label perangkat dipertahankan.
- Jika `labels.json` rusak, restore data/template tetap berjalan; label perangkat dipertahankan dan aplikasi mencatat warning di log (tanpa fallback ke `data.json`).

## Versi

Aplikasi ini masih **Beta**: **1.1.0-beta+4** (versionName `1.1.0-beta`, build `4`). Badge BETA dan teks "Versi Beta — fitur dapat berubah..." tetap ada.

## Instalasi

1. Unduh file APK release dari halaman rilis aplikasi.
2. Buka file APK dan izinkan pemasangan sumber aplikasi bila diminta.
3. Buka aplikasi dan lakukan pengaturan awal di halaman Toko/Printer.

Lihat README.md untuk detail build dan kompatibilitas perangkat.