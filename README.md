# Struk Bensin Eceran

Aplikasi Flutter untuk mencetak struk bensin eceran (pertalite/pertamax/DEX)
beserta riwayat transaksi di SQLite dan fitur cetak ulang (reprint).

## Fitur

- Formulir semua fields dapat diedit: nama/alamat/telp toko, tanggal-jam,
  receipt no, pump no, grade, harga per liter, nominal uang, dan vehicle no.
- Volume otomatis dihitung dari `Nominal / Unit Price` dan dibulatkan 2 desimal.
- Tanggal & jam: switch "Gunakan Waktu Saat Ini (Otomatis)"; bila dimatikan,
  `showDatePicker` dan `showTimePicker` untuk input manual.
- Receipt No otomatis nomor urut terakhir, dapat diubah manual.
- Grade dropdown PERTALITE/PERTAMAX/DEX atau pilihan "Lainnya..." untuk input manual.
- Simpan transaksi beserta snapshot header toko saat itu ke SQLite.
- Cetak ulang (reprint) dari riwayat dengan format dan data transaksi yang sama.
- Printer thermal Bluetooth (misalnya Gprinter GP-58N) melalui package
  `print_bluetooth_thermal`. Struktur 58 mm dibangun manual dengan helper
  `leftRight(left, right, 32)` dan `Generator.text`; tidak memakai
  `PosColumn`/`generator.row` dan tidak ada garis vertical. Hanya footer
  “Terima kasih” rata center; header, receipt no, dan baris tabel rata kiri.
  Bold Amount memakai `PosStyles(bold: true)` dalam satu panggilan
  `generator.text` per baris.
- Contoh struk cetak cepat dari halaman Pengaturan.
- Unit test untuk kalkulasi volume, nomor receipt, format teks struk,
  helper `leftRight`, dan struktur 17 baris pada kertas 58 mm.

## Parser template struk

Layout struk kini dijalankan melalui template JSON + `TemplateParser`
(menjadi `List<ReceiptOp>`) lalu `ReceiptRenderer` (ESC/POS). `ReceiptLine`
tidak diubah; ukuran karakter disimpan di `TextOp`, sedangkan align right
diterapkan sebagai leading padding, konsisten dengan `leftRight()` — bukan
properti `ReceiptLine`.

- Template default di-seed ke `receipt_templates` dengan `AppSettings` default
  (phone non-empty) agar struk dengan telepon menampilkan Tlp. Lihat
  known limitation Tlp di bawah.
- QR memakai `generator.qrcode()` dari `esc_pos_utils_plus 2.0.4`
  (parameter default: center, ukuran 4, correction L); align/bold/size di
  JSON belum diterapkan untuk QR.
- `image` dan `barcode` tersedia di model/JSON, tetapi parser belum
  mendukungnya dan melempar `UnsupportedElementException`; keduanya tidak
  dipakai di template default.
- Reprint memakai template aktif; transaksi lama mengikuti template terbaru.
  Kolom `template_id` pada tabel `receipts` ditunda ke fase berikutnya.
- Template default dan golden bytes menggunakan `CapabilityProfile.load(name: 'default')`;
  `esc_pos_utils_plus` dipin exact `2.0.4`.

### Known limitation: Tlp pada template default

Template default di-seed dengan AppSettings default agar struk dengan telepon menampilkan Tlp; konsekuensinya struk tanpa telepon menampilkan baris Tlp kosong. Solusi proper (conditional element) ditunda ke fase editor template.

### Perubahan perilaku: storePhone kosong

Saat alur cetak memakai template aktif dari DB (default hasil seeding), Receipt dengan `storePhone` kosong akan menampilkan baris `Tlp ` dengan spasi di akhir, sedangkan jalur lama yang kondisional tidak menampilkan baris tersebut. Ini konsekuensi dari seeding default dengan `AppSettings` default (phone non-empty) dan sudah diterima; solusi proper (conditional element) ditunda ke fase editor template. Test 3.4 membandingkan kasus ini dengan template hasil seed, bukan baseline per-receipt lama.

## Menjalankan

Dengan Flutter SDK terpasang:

```bash
flutter pub get
flutter run
```

Atau build APK:

```bash
flutter build apk --release --split-per-abi
```

APK hasilnya ada di:

- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
- `build/app/outputs/flutter-apk/app-x86_64-release.apk`

## Setup printer

1. Pasangkan printer GP-58N di pengaturan Bluetooth HP (pairing).
2. Buka **Pengaturan → Printer Thermal Bluetooth → Scan / Pilih Printer**.
3. Pilih printer dari daftar perangkat yang sudah terpair. Aplikasi menyimpan
   nama dan MAC printer.
4. Tekan **Cetak contoh struk** untuk menguji koneksi.
5. Isi formulir lalu tekan **Cetak & Simpan Struk**.

Printer perlu mendukung ESC/POS dan kertas 58 mm. Pada Android, aplikasi
menampilkan perangkat Bluetooth yang sudah terpair; printer yang belum
dipasang harus dipasang lebih dulu di pengaturan Bluetooth HP. Aplikasi
tidak lagi memakai koneksi TCP/IP atau permission `INTERNET`.

Permission Bluetooth yang digunakan: `BLUETOOTH_CONNECT` dan
`BLUETOOTH_SCAN` untuk Android 12+, serta `BLUETOOTH`/`BLUETOOTH_ADMIN`
untuk versi Android lebih lama. Izin dialihkan saat pertama kali scan.

## Riwayat dan reprint

Setiap transaksi disimpan di SQLite (`receipts`) dengan lengkap header toko,
tanggal-jam, grade, volume, harga, nominal, dan vehicle no. Halaman
**Riwayat** menampilkan transaksi terbaru; ikon print mencetak ulang transaksi
tersebut dengan datanya sendiri (bukan formulir yang sedang diketik), dan ikon
hapus menghapus transaksi setelah konfirmasi.

Nomor receipt tersimpan di tabel `settings` (`last_receipt_no`), sehingga nomor
berlanjut antar sesi aplikasi.

## Build CI/CD

Workflow `.github/workflows/build.yml` berjalan saat push ke `main`, pull
request, dan manual (`workflow_dispatch`). Langkahnya:

1. `flutter analyze`
2. `flutter test`
3. `flutter build apk --release --split-per-abi`
4. Upload APK tiap ABI sebagai artifact GitHub Actions.

Alur lokal scaffold Android (jika folder `android/` belum ada) dapat dijalankan
dengan:

```bash
flutter create --platforms=android --project-name strukbensin --org com.s5kw3 .
```

## Struktur

```
lib/
  main.dart
  data/database_helper.dart
  models/
    receipt_line.dart
    receipt_template.dart
  screens/
  services/
    default_receipt_template.dart
    receipt_builder.dart
    receipt_renderer.dart
    template_parser.dart
    thermal_printer.dart
  utils/
  test/
    calculation_test.dart
    receipt_no_test.dart
    receipt_text_test.dart
    receipt_layout_test.dart
    receipt_template_test.dart
        receipt_integration_test.dart
        receipt_template_fallback_test.dart
        template_parser_test.dart
    receipt_renderer_golden_test.dart
.github/workflows/build.yml
android/          (project Android Flutter)
```
