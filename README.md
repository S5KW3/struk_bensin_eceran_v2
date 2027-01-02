# abankPOS

Aplikasi Flutter **abankPOS** untuk mencetak struk bensin eceran
(pertalite/pertamax/DEX) beserta riwayat transaksi di SQLite dan fitur
cetak ulang (reprint).

## Nama & ikon

- Nama tampilan aplikasi: **abankPOS** (huruf kecil `a`, `POS` kapital).
- Ikon launcher: ikon asli `assets/icon/abankpos_icon_1024.png`
  (notebook hijau dengan POS outline), dipakai untuk legacy PNG dan
  adaptive foreground; ada juga monochrome outline + P untuk Android 13+.
  Legacy memakai latar putih penuh dan resolusi 48/72/96/144/192 px.
- Package id (`com.s5kw3.strukbensin`), skema DB v7, versi build, dan signing
  tidak berubah.
- Versi beta aktif: **1.1.0-beta+4** (versionName `1.1.0-beta`, build `4`);
  badge BETA di layar Tentang tetap ada.

## Kompatibilitas & build

- Target utama: Samsung J1 Ace, Android 5.1 / API 22.
- `minSdk = 22`. Catatan: Android 5.0 adalah API 21, jadi perangkat 5.0 tidak memenuhi minSdk ini.
- Flutter **3.32.8** (Dart 3.8). Flutter 3.35+ memakai `flutter.minSdkVersion = 24`, sehingga tidak dipakai untuk target API 22.
- Impeller nonaktif melalui
  `io.flutter.embedding.android.EnableImpeller=false`.
- `compileSdk`/`targetSdk` 36; APK release dibuat split per ABI:
  `arm64-v8a`, `armeabi-v7a`, dan `x86_64`.
- Plugin Android: `sqflite 2.4.2`, `path_provider 2.1.5`,
  `image_picker 1.1.2` + `image_picker_android 0.8.13+1`,
  `print_bluetooth_thermal 1.2.1`, `permission_handler 12.0.3`.
- APK release CI ditandatangani keystore permanen (lihat **Signing Release**);
  lokal fallback ke debug bila `android/key.properties` belum ada.

## Fitur

- Formulir semua fields dapat diedit: nama/alamat/telp toko, tanggal-jam,
  receipt no, pump no, grade, harga per liter, nominal uang, dan vehicle no.
- Volume otomatis dihitung dari `Nominal / Unit Price` dan dibulatkan 2 desimal.
- Tanggal & jam: switch "Gunakan Waktu Saat Ini (Otomatis)"; bila dimatikan,
  `showDatePicker` dan `showTimePicker` untuk input manual.
- Receipt No otomatis nomor urut terakhir, dapat diubah manual.
- Reset nomor resi berkala (harian/bulanan) dengan default "Tidak pernah" agar perilaku lama tetap berlaku.
- Cicilan bertahap untuk transaksi utang: tombol **Cicil** dan **Riwayat** per transaksi, dengan tabel `payments` dan audit terpisah.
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
- Manajemen multi-template: buat template kosong atau salin template default,
  rename, duplikat, hapus (template aktif tidak dapat dihapus), dan ganti
  template aktif.
- Editor template berbasis grid: tambah teks, divider, spacer, QR code,
  gambar/logo, dan baris 2/3 kolom; maksimum 50 elemen, dengan preview dan
  penyimpanan.
- Gambar/logo: pilih dari galeri, salin ke folder dokumen aplikasi, atur
  lebar/align, konversi grayscale, dan batas maksimum 384 px.
- Ekspor/impor template JSON dari Settings: ekspor semua template, impor file
  atau teks JSON dengan validasi; hasil impor disimpan sebagai non-aktif dan
  nama yang bentrok mendapat akhiran otomatis.
- Baris multi-kolom 2 atau 3 kolom dengan perataan dan bobot lebar; placeholder
  dapat dipasang per kolom.
- Placeholder dan formatter: `{{...}}` dengan format Rupiah/tanggal/jam, plus
  picker placeholder di editor termasuk kolom multi-kolom.
- Contoh struk cetak cepat dari halaman Pengaturan.
- Unit test untuk kalkulasi volume, nomor receipt, format teks struk,
  helper `leftRight`, dan struktur 17 baris pada kertas 58 mm.

### Batasan terpasang: ekspor/impor template dengan gambar/logo

Ekspor/impor template JSON menyimpan gambar/logo sebagai path lokal. Saat template diimpor ke perangkat lain, logo/gambar tidak tampil karena path lokal tidak berpindah. Ini **known limitation**, bukan bug. Solusi yang diusulkan (belum dikerjakan) adalah menyimpan gambar sebagai Base64 di JSON atau membungkus JSON + file gambar dalam paket ZIP.

### Batasan terpasang: nol bergaris pada printer tertentu

Beberapa printer thermal memakai nol bergaris (slashed zero) di font bawaan. Ini **known limitation perangkat**, bukan bug aplikasi. Gunakan self-test/DIP switch printer untuk mengubahnya; aplikasi tidak mengganti font global secara default karena belum terverifikasi dan berisiko mengubah layout.

### Backup/Restore menyertakan label struk

Backup ZIP kini memuat file `labels.json` di root dengan `label_pump`, `label_operator`, dan `label_vehicle`. Saat restore, label diterapkan setelah transaksi SQLite sukses, sehingga label kustom ikut kembali ke perangkat atau data aplikasi baru.

Format lama yang menyimpan label di `data.json` tetap dibaca untuk kompatibilitas. Backup tanpa `labels.json` dan tanpa label tetap aman; restore tidak error dan label perangkat dipertahankan. Jika `labels.json` rusak, restore data/template tetap berjalan, label perangkat tidak diubah, dan aplikasi mencatat warning (tanpa fallback ke `data.json`).

### Ekspor Transaksi CSV

Halaman Pengaturan memiliki tombol **Ekspor Transaksi (CSV)**. Semua transaksi diambil dari database dan diurutkan berdasarkan tanggal/waktu. File `transaksi_YYYYMMDD_HHmmss.csv` ditulis di folder Download.

- File UTF-8 BOM (`EF BB BF`) agar Excel membaca teks Indonesia dengan benar.
- Pemisah kolom koma; desimal memakai titik (mis. `1.50`) agar tidak bertabrakan dengan pemisah kolom.
- Tanggal `dd/MM/yyyy`, waktu `HH:mm`, dan volume dua desimal.
- Nilai yang memuat koma, kutip, atau newline di-escape dengan tanda kutip ganda.
- Bila tidak ada data, aplikasi menampilkan "Belum ada data untuk diekspor" dan tidak membuat file kosong.
- Kolom Kendaraan memakai `vehicle_no`; Operator memakai kolom `operator`.

### Label Struk (kasir umum)

Pola kertas bensin (pompa) dapat dipakai sebagai kasir umum: Pompa/Meja,
Operator/Kasir, dan Nopol/Pembeli. Label ini tidak mengubah header CSV.

- Halaman **Pengaturan → Label Struk** memakai 3 field teks dan tombol
  **Simpan Pengaturan**. Nilai disimpan di `SharedPreferences`:
  `label_pump` (default `Pompa/Meja`), `label_operator` (default
  `Operator/Kasir`), dan `label_vehicle` (default `Nopol/Pembeli`).
- Form halaman utama memakai label tersebut untuk field pompa, operator, dan
  kendaraan.
- Placeholder template tetap `{{pump}}`, `{{operator}}`, dan `{{vehicle}}`.
  Alias berikut juga diparse dan menunjuk ke field yang sama:
  `{{table}}` → `{{pump}}`, `{{cashier}}` → `{{operator}}`, dan
  `{{customer}}` → `{{vehicle}}` untuk template lama. Setelah fitur utang,
    `{{customer}}` tetap membaca `vehicle` (bukan `customerName`); lihat bagian
    **Beranda Compact & Field Pelanggan (Opsi A)** dan **Utang Pelanggan (MVP)**.
    Placeholder lama tetap berfungsi.
- Ekspor/impor CSV tetap memakai header kanonik `Pompa`, `Operator`,
  dan `Kendaraan`, sehingga laporan konsisten meski label yang ditampilkan
  berubah.

### Beranda Compact & Field Pelanggan (Opsi A)

Beranda utama memakai `CompactHomeScreen` dengan ringkasan harian, grid produk
4 kolom, form volume/total, keranjang, dan area pembayaran. Header toko (logo,
nama toko, dan alamat singkat) beserta aksi **Riwayat** dan **Pengaturan**
pindah ke AppBar; tidak ada lagi kartu header terpisah. Formulir lama
(tanggal/jam besar, transaksi/grade/produk) tidak lagi muncul di Beranda;
fungsinya tetap di layar masing-masing.

### Beranda v2 (PR #55)

- Header toko dan aksi **Riwayat**/**Pengaturan** berada di AppBar.
- Meta 3 kolom di paling atas body, sebelum ringkasan/produk:
  **Nomor Resi | Meja | Kasir/Operator**. Label Meja mengikuti
  `settings.pump`; label Kasir/Operator mengikuti `settings.operator`.
- Validasi wajib sebelum **Simpan saja**, **Preview**, dan **Cetak**:
  Nomor Resi harus terisi dan berupa angka; Meja dan Kasir/Operator tidak
  boleh kosong. Jika salah satunya invalid, ketiga jalur ditolak, dengan
  border error merah, pesan kecil di field, dan SnackBar error.
- Keranjang menampilkan judul **Keranjang**, badge jumlah, dan tombol
  **Kosongkan** tetap utuh satu baris pada lebar ~360 dp.
- Segmented control pembayaran penuh lebar, font 11, dan padding 7/12;
  “Bayar Sebagian” tetap utuh satu baris.
- Grid produk menampilkan semua produk; nama produk bisa dua baris.
- Input Volume (suffix satuan) dan Total bayar; tombol **+ Tambah ke Keranjang**
  hanya aktif bila keduanya terisi.
- Pembayaran memiliki status **Lunas**, **Bayar Sebagian**, dan **Bayar Nanti**,
  dengan field `vehicle` SELALU tampil di area Pembayaran, termasuk Lunas.
  `customerName` tidak lagi input terpisah.
- Label `vehicle` mengikuti label configurable di
  **Pengaturan → Label Struk** (default `Nopol/Pembeli`; pengguna bisa
  mengganti `Pelanggan`). Nilainya dual-purpose: bisa nama pelanggan atau nomor
  kendaraan; tidak ada validasi format plat nomor.
- Layar Preview memakai AppBar **“Preview Struk”**; menu Kelola Template tetap
  **“Template Struk”**.
- Aksi `Preview`, `Simpan saja`, dan `Cetak` satu baris. Proporsi 6/7/5;
  font Simpan/Cetak 12, Preview 14, supaya semua label utuh di layar sempit.
- Routing status:
  - **Lunas:** `vehicle` opsional. Saat simpan, `receipts.vehicle = nilai` dan
    `receipts.customerName = ""`.
  - **Bayar Sebagian / Bayar Nanti:** `vehicle` wajib. Kosong memblokir Simpan/
    Cetak dengan error sesuai label; saat simpan, `vehicle = customerName = nilai`.
- CSV tetap kanonik: Lunas + Inah → `Kendaraan=Inah`, `Pelanggan=""`;
  Partial + Budi → `Kendaraan=Budi`, `Pelanggan=Budi`; Unpaid + Inah →
  `Kendaraan=Inah`, `Pelanggan=Inah`.
- Placeholder: `{{customer}}` dan `{{vehicle}}` membaca `vehicle`;
  `{{customerName}}` membaca `customerName` (kosong saat Lunas, sama dengan
  `vehicle` saat partial/unpaid); `{{paymentNote}}`/`{{paymentNoteShort}}`
  memakai `customerName`.
- Daftar Utang menampilkan `customerName` (yang sudah disalin dari `vehicle`);
  logika cicilan/Backup-Restore tidak berubah.
- Template dengan label "Nama" dapat memakai `{{vehicle}}` sehingga nama atau
  nopol tampil untuk semua status; template default tetap memakai
  `Vehicle/Pembeli: {{vehicle}}`.

### CRUD Produk

Halaman **Pengaturan → Produk** mengelola katalog produk:

- **Tambah**: FAB **+ Tambah** membuka form Nama Produk, Harga Satuan, dan
  Satuan. Nama dan satuan wajib diisi; harga harus lebih dari 0.
- **Edit**: ikon pensil per baris membuka form yang terisi prefilled dengan data
  produk yang dipilih.
- **Hapus**: ikon sampah meminta konfirmasi; produk baru dihapus setelah
  konfirmasi.
- **Aktif/Nonaktif**: switch per baris mengubah status produk tanpa menghapus
  datanya.
- Daftar menampilkan semua produk, termasuk produk nonaktif, dengan status
  aktif/nonaktif. Produk nonaktif tidak muncul di grid pembelian karena layar
  pembelian hanya mengambil produk aktif.
- Setelah tambah, edit, hapus, atau toggle, daftar memuat ulang otomatis dan
  menampilkan snackbar konfirmasi.
- Snapshot harga dan satuan: transaksi lama menyimpan salinan harga/satuan
  produk saat transaksi dibuat. Mengedit harga atau satuan katalog tidak
  mengubah transaksi lama; transaksi baru memakai harga/satuan terbaru. Misalnya
  GAS LPG 3KG Rp 22.000 sebelum edit, transaksi lama tetap Rp 22.000, sedangkan
  transaksi setelah edit ke Rp 23.000 memakai Rp 23.000.

### Reset Nomor Resi

Halaman **Pengaturan → Nomor Resi** menambah mode reset berkala:

- **Tidak pernah** (default): nomor naik terus, perilaku lama.
- **Reset tiap hari** atau **Reset tiap bulan**: saat periode berubah, nomor
  kembali ke nilai awal lalu bertambah normal setelah transaksi disimpan.
- Nilai awal setelah reset default `000001` dan bisa diubah kustom (mis.
  `000100`).
- Tombol **Reset sekarang** mengembalikan nomor ke nilai awal sekarang dengan
  konfirmasi.
- Layar menampilkan nomor terakhir, nomor berikutnya, mode, nilai awal, dan
  tanggal/bulan reset terakhir.

Mode dan periode disimpan di `SharedPreferences`. Pengguna yang tidak
mengaktifkan mode reset tidak mengalami perubahan perilaku nomor resi.
Preferensi reset **tidak ikut Backup/Restore**; hanya `last_receipt_no` yang
masih ikut backup. Ini known limitation, bukan bug (lihat issue #36 dan
masalah opsional untuk sertakan preferensi reset pada backup/restore).

### Utang Pelanggan & Cicilan Bertahap

Skema database naik ke v7 (`databaseVersion = 7`). Migrasi v5→v6 menambah kolom
pada `receipts` dan mem-backfill transaksi lama sebagai lunas; migrasi v6→v7
menambah tabel `payments` dan index `idx_payments_receipt`, tanpa mengubah
struktur tabel yang ada:

```sql
CREATE TABLE payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  receipt_id INTEGER NOT NULL,
  amount INTEGER NOT NULL,
  paid_at INTEGER NOT NULL,
  note TEXT NULL,
  created_at INTEGER NOT NULL,
  FOREIGN KEY(receipt_id) REFERENCES receipts(id) ON DELETE CASCADE
);
CREATE INDEX idx_payments_receipt ON payments(receipt_id);
```

- Status valid: `paid` (Lunas), `partial` (Bayar Sebagian), `unpaid`
  (Bayar Nanti). Form Beranda menampilkan satu field `vehicle` (label
  configurable, default `Nopol/Pembeli`; pengguna bisa `Pelanggan`) di area
  Pembayaran untuk semua status. Lunas: `vehicle` opsional; simpan
  `vehicle=nilai`, `customerName=""`. Partial/unpaid: `vehicle` wajib; kosong
  memblokir Simpan/Cetak dengan error; saat simpan
  `vehicle=customerName=nilai`. Partial menampilkan Jumlah Dibayar dan sisa
  live; amountPaid harus `0 < amountPaid < total`. Unpaid menyimpan
  `amountPaid = 0` dan `amountDue = total`.
- Transaksi lama otomatis menjadi `paid`, `amountPaid = total`, `amountDue = 0`,
  dan `customerName = NULL`. Migrasi idempotent dan tidak menambah baris.
  Transaksi lama tidak mendapat baris `payments`.
- **Pengaturan → Daftar Utang** menampilkan transaksi `unpaid`/`partial`
  (terbaru dulu), ringkasan sisa, tombol **Tandai Lunas**, dan untuk setiap
  kartu tombol **Cicil** plus **Riwayat**.
- **Cicil** membuka dialog *Catat Pembayaran Cicilan* dengan Jumlah (wajib,
  `> 0` dan `<= sisa`), Tanggal (default hari ini) dan Catatan opsional.
  Simpan melakukan insert `payments` dan update `receipts.amountPaid`/
  `amountDue`/`paymentStatus` dalam satu transaksi atomik. Jika sisa habis,
  status menjadi `paid`, `amountDue = 0`, dan kartu hilang dari daftar.
  Jumlah melebihi sisa atau nol/negatif ditolak.
- **Tandai Lunas** tetap perilaku lama: menghitung ulang total dari
  `receipt_items` (fallback `receipts.amount`), lalu menulis `paid`,
  `amountPaid = total`, `amountDue = 0`, tanpa menambah baris `payments`.
- **Riwayat** menampilkan daftar pembayaran cicilan per transaksi (tanggal,
  jumlah, catatan). Tombol hapus sengaja tidak disertakan di MVP.
- CSV menambah 4 kolom di akhir: `Pelanggan`, `Status Pembayaran`,
  `Dibayar`, `Sisa Utang`. Status memakai label Indonesia; header tetap kanonik
  untuk kolom lama. CSV tidak mencakup ringkasan cicilan (bisa jadi issue
  opsional terpisah).
- Placeholder template: `{{vehicle}}` dan alias legacy `{{customer}}` membaca
  `vehicle`; `{{customerName}}` membaca `customerName` (kosong saat Lunas, sama
  dengan `vehicle` saat partial/unpaid); `{{paymentStatus}}` memunculkan label
  Indonesia (`Lunas`/`Bayar Sebagian`/`Bayar Nanti`); `{{paymentNote}}` dan
  `{{paymentNoteShort}}` memakai `customerName`; `{{amountPaid|currency}}` dan
  `{{amountDue|currency}}` memformat rupiah.
- Gunakan `{{vehicle}}` bila ingin memaksa nomor kendaraan. Untuk nama pelanggan
  di partial/unpaid, gunakan `{{customerName}}`; saat Lunas itu kosong. Template
  dengan label "Nama" dapat memakai `{{vehicle}}` agar nama/nopol tampil semua
  status.
- `PlaceholderPicker` memiliki grup **Utang / Pembayaran** dengan keempat chip
  di atas; grup ini muncul di editor 1 kolom dan 2/3 kolom, dan tap menyisipkan
  token ke kolom yang aktif.
- Backup/Restore: manifest backup baru memakai `schemaVersion: 7` dan
  menyertakan `payments` pada `data.json` serta `counts.payments`. Restore v7
  memulihkan transaksi, status, `amountPaid`/`amountDue`, dan riwayat cicilan
  secara atomik. Restore backup v6 (tanpa tabel `payments`) tetap kompatibel:
  data transaksi/utang lama pulih, `payments` kosong, dan aplikasi tidak crash;
  cicilan baru untuk transaksi lama tetap bisa dicatat setelah restore.
- Known limitation: template default belum memuat `{{paymentNote}}`
  (placeholder itu didukung dan bisa dipakai di template kustom); label struk
  kini ikut Backup/Restore via `labels.json` (issue #31 selesai), sedangkan
  preferensi reset nomor resi tidak ikut Backup/Restore (issue #36/#46),
  sedangkan `last_receipt_no` tetap ikut backup. Opsional/telah direncanakan
  tetapi belum diimplementasi: hapus payment untuk koreksi cicilan, Tandai
  Lunas sebagai payment row audit, dan ringkasan cicilan di CSV.

## Parser template struk

Layout struk kini dijalankan melalui template JSON + `TemplateParser`
(menjadi `List<ReceiptOp>`) lalu `ReceiptRenderer` (ESC/POS). `ReceiptLine`
tidak diubah; ukuran karakter disimpan di `TextOp`, sedangkan align right
diterapkan sebagai leading padding, konsisten dengan `leftRight()` — bukan
properti `ReceiptLine`.

- Template default di-seed dan disinkronkan saat database dibuka dengan
  `canonicalDefaultTemplate` (header/receiptNo rata kiri, footer center).
  Parser melewatkan baris text bila semua placeholder-nya kosong, sehingga
  `Tlp {{storePhone}}` tidak dicetak saat `storePhone` kosong.
- QR memakai `generator.qrcode()` dari `esc_pos_utils_plus 2.0.4`
  (parameter default: center, ukuran 4, correction L); align/bold/size di
  JSON belum diterapkan untuk QR.
- `image` didukung: `ImageElement` menyimpan `path`, `width` opsional, dan
  `align`; renderer mengubahnya ke grayscale dan membatasi lebar maksimum 384 px.
- `barcode` masih ada di model/JSON, tetapi parser belum mendukungnya dan
  melempar `UnsupportedElementException`; barcode tidak dipakai di template
  default.
- Reprint memakai template aktif; transaksi lama mengikuti template terbaru.
  Kolom `template_id` pada tabel `receipts` ditunda ke fase berikutnya.
- Template default dan golden bytes menggunakan `CapabilityProfile.load(name: 'default')`;
  `esc_pos_utils_plus` dipin exact `2.0.4`.

### Template default dan storePhone kosong

Template default disinkronkan saat database dibuka (`syncDefaultTemplateIfNeeded`) dengan template kanonik (`canonicalDefaultTemplate`): header dan `Receipt No.` selalu rata kiri, footer tetap center, dan `Tlp {{storePhone}}` hanya dicetak bila telepon terisi. Saat `storePhone` kosong, baris tersebut dilewati oleh parser sehingga tidak ada baris `Tlp ` kosong. Template dengan struktur custom tidak ditimpa.

### Multi-template

Template tersimpan di database dan dikelola dari halaman daftar template.
Aksi yang tersedia: membuat template baru (kosong atau salin default),
rename, duplikat, hapus, dan memilih template aktif. Template aktif tidak
dapat dihapus. Halaman editor memakai state template aktif dan menyimpan
perubahan ke template yang sedang dibuka.

### Baris 2/3 kolom

Elemen `row` memakai JSON `"columns"` dengan 2 atau 3 kolom. Setiap kolom memiliki
`text`, `align`, dan `weight` (default 1), plus properti opsional `bold`
(default `false`). Parser menerjemahkannya ke `RowOp`; renderer memetakan ke
`generator.row()` dengan `PosColumn` dan menerapkan bold per kolom. Lebar kolom
dinormalkan ke 12 unit ESC/POS dan bobot dihitung proporsional. Editor 2/3 kolom
memiliki toggle **Tebal** per kolom; nilai tersimpan ke JSON. Template lama
tanpa `bold` tetap valid dan dicetak normal. Tipe alias
`"multiColumn"` masih diterima untuk kompatibilitas.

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

## Signing Release

### Lokal

1. Letakkan keystore permanen, misalnya `android/strukbbm.jks`.
2. Buat `android/key.properties` (jangan di-commit):

```properties
storeFile=../strukbbm.jks
storePassword=GANTI_INI
keyAlias=strukbbm
keyPassword=GANTI_INI
```

`storeFile` dibaca relatif terhadap `android/app/`. Gunakan path absolut bila
keystore di luar folder tersebut.
3. Build:

```bash
flutter build apk --release --split-per-abi
```

Bila `android/key.properties` tidak ada, Gradle otomatis fallback ke
`signingConfigs.debug` agar build lokal tetap berjalan. Bila file ada tetapi
keys/kunci keystore tidak lengkap, build gagal secara eksplisit alih-alih
diam-diam memakai debug.

### CI

Workflow membaca empat secret berikut:

- `ANDROID_KEYSTORE_BASE64` — isi base64 dari file keystore
  (`base64 -w0 strukbbm.jks` pada Linux/macOS).
- `ANDROID_STORE_PASSWORD`
- `ANDROID_KEY_ALIAS` — `strukbbm`
- `ANDROID_KEY_PASSWORD`

Workflow mendekode keystore ke `$RUNNER_TEMP/keystore.jks`, membuat
`android/key.properties` sementara, build APK split per ABI, lalu membuktikan
tiga APK release ditandatangani sertifikat yang sama dan `minSdkVersion=22`.
Fingerprint SHA-256 certificate dicetak di log CI. Setelah build/verifikasi,
`keystore.jks` dan `key.properties` dihapus; keduanya juga tidak di-commit
(`.gitignore`).

> Catatan transisi: jika aplikasi lama di HP dipasang dari APK debug, Android
> biasanya menolak update dari APK release karena sertifikat berbeda. Untuk
> transisi pertama, uninstall dengan backup data atau pasang di perangkat
> bersih; setelah keystore permanen aktif, update in-place akan aman.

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
