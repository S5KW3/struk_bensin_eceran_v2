import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/receipt_template.dart';

/// Abstraksi pemilihan gambar agar UI dapat diuji tanpa plugin platform.
abstract class LogoImageStore {
  Future<ImageElement?> pickImage();
}

/// Menyimpan gambar terpilih ke folder dokumen aplikasi, sehingga path
/// tetap valid setelah aplikasi di-restart dan gambar tidak hilang saat
/// aplikasi dipindah ke folder download.
class AppLogoImageStore implements LogoImageStore {
  AppLogoImageStore({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ImageElement?> pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return null;

    final directory = await getApplicationDocumentsDirectory();
    final extension = _safeExtension(picked.name);
    final target = File(
      '${directory.path}/template_${DateTime.now().microsecondsSinceEpoch}'
      '$extension',
    );

    await File(picked.path).copy(target.path);
    return ImageElement(target.path);
  }

  static String _safeExtension(String name) {
    final extension = p.extension(name).toLowerCase();
    if (['.jpg', '.jpeg', '.png', '.webp'].contains(extension)) return extension;
    return '.img';
  }
}