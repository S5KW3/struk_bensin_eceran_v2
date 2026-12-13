## Ringkasan

Draft PR untuk menyempurnakan UI Editor gambar/logo dan menambahkan fitur teks multi-kolom 2 dan 3 kolom.

### A. Penyempurnaan Edit Gambar/Logo

- `ImageElement` kini menyimpan `align` (`Kiri`, `Tengah`, `Kanan`). Renderer meneruskan nilai ini ke `generator.image()` melalui `PosAlign`.
- Input teks "Lebar (piksel)" diganti slider 50–384 px; indikator ukuran diperbarui real-time saat slider digeser.
- Sheet Edit Gambar menampilkan preview gambar langsung. Ukuran preview mengikuti nilai slider, sehingga perubahan terasa saat digeser.
- Penyimpanan gambar tetap ke folder internal aplikasi; gambar dipilih dari galeri via `image_picker`.

### B. Fitur Teks Multi-Kolom 2 & 3 Kolom

- Model JSON baru `"row"` (dan alias kompatibel `"multiColumn"`) berisi `columns` dengan properti `text`, `align`, dan `weight` (default 1). Hanya 2 atau 3 kolom yang didukung.
- Parser menerjemahkan `MultiColumnElement` menjadi `RowOp`.
- Renderer memetakan `RowOp` ke `generator.row()` dengan `PosColumn` untuk tiap kolom. Lebar kolom dinormalkan ke 12 unit ESC/POS; bobot dihitung proporsional (mis. 2:1 menghasilkan 8:4).
- UI "Tambah Elemen" memakai menu **Teks 2 Kolom** dan **Teks 3 Kolom**. Bottom sheet memungkinkan mengisi teks setiap kolom dan perataan kolom secara terpisah.
- Daftar editor menampilkan indikasi `Row: 2 Kolom` / `Row: 3 Kolom` beserta ringkasan kolom dan perataan/bobot.

### C. Test

- `test/multi_column_test.dart`: round-trip JSON row 2/3 kolom, layout 12 unit dengan bobot, parser `RowOp`, dan renderer baris multi-kolom.
- Test renderer gambar memastikan align Kiri/Tengah/Kanan menghasilkan perintah/bytes yang berbeda.
- Widget test pada `template_editor_screen_test.dart`: menu Teks 2/3 Kolom, input teks per kolom, dan simpan state ke daftar editor.
- Test parser lama tetap dijalankan untuk memastikan tidak ada perubahan pada template default.

### D. Batasan / Dampak

- Alur cetak teks tunggal, QR, dan gambar yang sudah berjalan tidak diubah secara semantik.
- Gambar tetap dikonversi grayscale dan dibatasi maksimum 384 px sebelum dikirim.
- Barcode tetap ditolak oleh parser; tidak ada perubahan pada flow barcode yang sudah ada.

## Cek CI

- [x] `flutter analyze`
- [x] `flutter test`
- [x] Build Android APK

CI terakhir: **SUCCESS** (`Analyze, Test & Build APK`, run 48944796673).

PR ini **draft** dan belum di-merge; menunggu review.