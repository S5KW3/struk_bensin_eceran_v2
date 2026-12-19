/// Penerjemahan karakter tipografi yang tidak aman untuk code table printer
/// ke ASCII. Dipakai hanya di lapisan renderer cetak, bukan UI/Preview/CSV.
const Map<String, String> _printReplacements = {
  '\u00D7': 'x', // ×
  '\u00F7': '/', // ÷
  '\u2013': '-', // en dash
  '\u2014': '-', // em dash
  '\u2018': "'", // left single quotation mark
  '\u2019': "'", // right single quotation mark
  '\u201C': '"', // left double quotation mark
  '\u201D': '"', // right double quotation mark
  '\u2026': '...', // ellipsis
};

String sanitizePrintText(String input) {
  if (input.isEmpty) return input;

  var output = input;
  for (final MapEntry<String, String> entry in _printReplacements.entries) {
    output = output.replaceAll(entry.key, entry.value);
  }
  return output;
}