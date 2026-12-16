/// Satu baris item dalam struk. Untuk migrasi lama, item sintetis dibuat
/// dari field receipts (grade, volume, unit_price, amount).
class ReceiptItem {
  ReceiptItem({
    this.id,
    required this.receiptId,
    this.productId,
    required this.productName,
    this.unit = 'L',
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
  });

  final int? id;
  final int receiptId;
  final int? productId;
  final String productName;
  final String unit;
  final double quantity;
  final int unitPrice;
  final int subtotal;

  ReceiptItem copyWith({
    int? id,
    int? receiptId,
    int? productId,
    String? productName,
    String? unit,
    double? quantity,
    int? unitPrice,
    int? subtotal,
  }) {
    return ReceiptItem(
      id: id ?? this.id,
      receiptId: receiptId ?? this.receiptId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      unit: unit ?? this.unit,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      subtotal: subtotal ?? this.subtotal,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'receipt_id': receiptId,
      'product_id': productId,
      'product_name': productName,
      'unit': unit,
      'quantity': quantity,
      'unit_price': unitPrice,
      'subtotal': subtotal,
    };
  }

  factory ReceiptItem.fromMap(Map<String, Object?> map) {
    return ReceiptItem(
      id: map['id'] as int?,
      receiptId: map['receipt_id'] as int,
      productId: map['product_id'] as int?,
      productName: map['product_name'] as String? ?? '',
      unit: map['unit'] as String? ?? 'L',
      quantity: (map['quantity'] as num?)?.toDouble() ?? 0,
      unitPrice: (map['unit_price'] as num?)?.toInt() ?? 0,
      subtotal: (map['subtotal'] as num?)?.toInt() ?? 0,
    );
  }
}