/// Produk dalam katalog dinamis.
///
/// Harga disimpan dalam rupiah sebagai integer tanpa desimal. [unit] bisa
/// L, kg, tabung, pcs, atau satuan lain yang ditentukan pengguna.
class Product {
  Product({
    this.id,
    required this.name,
    required this.price,
    required this.unit,
    this.isActive = true,
    this.sortOrder,
    this.category,
    this.isFavorite = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final int? id;
  final String name;
  final int price;
  final String unit;
  final bool isActive;
  final int? sortOrder;
  final String? category;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  Product copyWith({
    int? id,
    String? name,
    int? price,
    String? unit,
    bool? isActive,
    int? sortOrder,
    String? category,
    bool? isFavorite,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      unit: unit ?? this.unit,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
      category: category ?? this.category,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'unit': unit,
      'is_active': isActive ? 1 : 0,
      'sort_order': sortOrder ?? 0,
      'category': category,
      'is_favorite': isFavorite ? 1 : 0,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory Product.fromMap(Map<String, Object?> map) {
    return Product(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      unit: map['unit'] as String? ?? 'L',
      isActive: (map['is_active'] as int? ?? 0) == 1,
      sortOrder: map['sort_order'] as int?,
      category: map['category'] as String?,
      isFavorite: (map['is_favorite'] as int? ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at'] as int? ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        map['updated_at'] as int? ?? 0,
      ),
    );
  }
}
