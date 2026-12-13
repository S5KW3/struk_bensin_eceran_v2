## Ringkasan

Menambahkan dukungan elemen **Gambar/Logo** pada template struk, termasuk UI Editor dan rendering ESC/POS.

Perubahan utama:

- `ImageElement` kini menyimpan `path` (lokasi file di HP) dan `width` opsional (piksel). JSON lama berbasis `content` masih bisa dibaca.
- `TemplateParser` memetakan `ImageElement` menjadi `ImageOp`; barcode tetap ditolak.
- `ReceiptRenderer` membaca file gambar, mengubahnya ke grayscale, me-resize maksimum **384 px**, lalu mengirim via `generator.image()` dari `esc_pos_utils_plus`.
- Editor tambah elemen ada pilihan **Gambar / Logo**; gambar dipilih dari galeri, disalin ke folder dokumen aplikasi, dan disimpan sebagai path. Edit gambar menampilkan thumbnail/path dan opsi lebar.
- Daftar elemen menampilkan thumbnail gambar.

## Kepatuhan batasan

- Alur cetak teks/QR tidak diubah.
- Gambar hanya lewat `generator.image()`.
- Ukuran maksimum 384 px; gambar lebih besar diredisi, gambar lebih kecil tidak dinaikkan.
- Konversi grayscale dilakukan sebelum `generator.image()`.

## Dependency

- `image_picker` untuk memilih dari galeri.
- `path_provider` untuk folder dokumen aplikasi.
- `image` untuk decode/resize/grayscale.

## Android

Menambahkan `READ_MEDIA_IMAGES` dan `READ_EXTERNAL_STORAGE` (`maxSdkVersion=32`) untuk kompatibilitas pemilihan gambar pada perangkat lebih lama.

## Test

- Test model JSON: schema baru `path`/`width`, kompatibilitas `content` lama, validasi path/width.
- Test parser: `ImageOp` dengan path/width/align; barcode tetap ditolak.
- Test renderer: target width dibatasi 384, render gambar menghasilkan bytes, path hilang menimbulkan `FormatException`.
- Widget test: editor memilih gambar dan menampilkannya di daftar elemen.

PR ini **draft** dan belum di-merge; menunggu review.