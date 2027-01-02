/// Inisial dua huruf untuk produk tanpa foto.
///
/// Dengan dua atau lebih kata, memakai huruf pertama kata pertama dan kata
/// kedua. Dengan satu kata, memakai dua huruf pertama.
String productInitials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return '??';

  if (words.length >= 2) {
    final first = words.first.substring(0, 1).toUpperCase();
    final second = words[1].substring(0, 1).toUpperCase();
    return '$first$second';
  }

  final word = words.single;
  return word.length >= 2
      ? word.substring(0, 2).toUpperCase()
      : word.toUpperCase();
}
