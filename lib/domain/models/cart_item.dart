import 'product.dart';

class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
    this.useWholesalePrice = false,
    this.customPrice,
    this.customId,
  });

  final Product product;
  final int quantity;
  final bool useWholesalePrice;
  final double? customPrice;
  final String? customId;

  bool get isCustomItem => customId != null || product.id == null;

  String get itemKey => customId ?? 'p_${product.id}';

  bool get hasCustomPrice => customPrice != null;

  double get defaultUnitPrice =>
      (useWholesalePrice && product.wholesalePrice > 0)
          ? product.wholesalePrice
          : product.sellingPrice;

  double get unitPrice => customPrice ?? defaultUnitPrice;

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({
    Product? product,
    int? quantity,
    bool? useWholesalePrice,
    double? customPrice,
    bool clearCustomPrice = false,
    String? customId,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      useWholesalePrice: useWholesalePrice ?? this.useWholesalePrice,
      customPrice: clearCustomPrice ? null : (customPrice ?? this.customPrice),
      customId: customId ?? this.customId,
    );
  }
}
