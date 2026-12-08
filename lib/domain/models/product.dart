class Product {
  const Product({
    this.id,
    required this.name,
    required this.quantity,
    required this.priceCode,
    required this.sellingPrice,
    this.wholesalePrice = 0.0,
    this.costPrice = 0.0,
    this.category = '',
    this.warranty = '',
    this.serialNumber = '',
    this.imageRelativePath,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final int quantity;
  final String priceCode;
  final double sellingPrice;
  final double wholesalePrice;
  final double costPrice;
  final String category;
  final String warranty;
  final String serialNumber;
  final String? imageRelativePath;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isInStock => quantity > 0;

  Product copyWith({
    int? id,
    String? name,
    int? quantity,
    String? priceCode,
    double? sellingPrice,
    double? wholesalePrice,
    double? costPrice,
    String? category,
    String? warranty,
    String? serialNumber,
    String? imageRelativePath,
    bool clearImage = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      priceCode: priceCode ?? this.priceCode,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      costPrice: costPrice ?? this.costPrice,
      category: category ?? this.category,
      warranty: warranty ?? this.warranty,
      serialNumber: serialNumber ?? this.serialNumber,
      imageRelativePath: clearImage
          ? null
          : (imageRelativePath ?? this.imageRelativePath),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
