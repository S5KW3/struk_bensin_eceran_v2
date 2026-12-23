import 'dart:math' as math;

import '../models/receipt_reset_settings.dart';

String previousReceiptNumber(String number) {
  final trimmed = number.trim();
  final match = RegExp(r'(\d+)$').firstMatch(trimmed);
  if (match == null) return '000000';

  final digits = match.group(1)!;
  final value = int.parse(digits) - 1;
  if (value <= 0) return '000000';
  final width = math.max(6, digits.length);
  return value.toString().padLeft(width, '0');
}

String nextReceiptNumber(String? previous) {
  final trimmed = (previous ?? '').trim();
  if (trimmed.isEmpty) return _format(1, 6);

  final match = RegExp(r'(\d+)$').firstMatch(trimmed);
  if (match == null) return _format(1, 6);

  final digits = match.group(1)!;
  final next = int.parse(digits) + 1;
  final width = math.max(6, digits.length);
  return _format(next, width);
}

String _format(int value, int width) => value.toString().padLeft(width, '0');

({String number, ReceiptResetSettings settings, bool reset}) nextReceiptNumberFor({
  required String? lastReceiptNo,
  required ReceiptResetSettings settings,
  required DateTime now,
}) {
  if (settings.needsReset(now)) {
    return (
      number: settings.startNumber,
      settings: settings.markReset(now),
      reset: true,
    );
  }
  return (
    number: nextReceiptNumber(lastReceiptNo),
    settings: settings,
    reset: false,
  );
}
