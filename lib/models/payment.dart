class Payment {
  const Payment({
    this.id,
    required this.receiptId,
    required this.amount,
    required this.paidAt,
    this.note,
    required this.createdAt,
  });

  final int? id;
  final int receiptId;
  final int amount;
  final DateTime paidAt;
  final String? note;
  final DateTime createdAt;

  Payment copyWith({
    int? id,
    int? receiptId,
    int? amount,
    DateTime? paidAt,
    String? note,
    DateTime? createdAt,
  }) {
    return Payment(
      id: id ?? this.id,
      receiptId: receiptId ?? this.receiptId,
      amount: amount ?? this.amount,
      paidAt: paidAt ?? this.paidAt,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'receipt_id': receiptId,
      'amount': amount,
      'paid_at': paidAt.millisecondsSinceEpoch,
      'note': note,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory Payment.fromMap(Map<String, Object?> map) {
    return Payment(
      id: map['id'] as int?,
      receiptId: map['receipt_id'] as int,
      amount: map['amount'] as int,
      paidAt: DateTime.fromMillisecondsSinceEpoch(map['paid_at'] as int),
      note: map['note'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at'] as int,
      ),
    );
  }
}