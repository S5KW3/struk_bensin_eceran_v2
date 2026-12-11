const int receiptWidth = 32;

class ReceiptLine {
  const ReceiptLine(this.text, {this.bold = false, this.center = false});

  final String text;
  final bool bold;
  final bool center;
}

String leftRight(String left, String right, int width) {
  final remaining = width - left.length - right.length;
  if (remaining < 0) return left + right;
  return left + (' ' * remaining) + right;
}

List<String> wrapReceiptLine(String text, {int maxChars = receiptWidth}) {
  if (maxChars <= 0) return [text];

  final lines = <String>[];
  for (final paragraph in text.split('\n')) {
    if (paragraph.isEmpty) {
      lines.add('');
      continue;
    }

    final buffer = StringBuffer();
    var count = 0;
    for (final rune in paragraph.runes) {
      if (count == maxChars) {
        lines.add(buffer.toString());
        buffer.clear();
        count = 0;
      }
      buffer.writeCharCode(rune);
      count++;
    }
    lines.add(buffer.toString());
  }
  return lines;
}