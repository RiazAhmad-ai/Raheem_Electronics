import 'product.dart';

class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
    this.useWholesalePrice = false,
  });

  final Product product;
  final int quantity;
  final bool useWholesalePrice;

  double get unitPrice => (useWholesalePrice && product.wholesalePrice > 0)
      ? product.wholesalePrice
      : product.sellingPrice;

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({
    Product? product,
    int? quantity,
    bool? useWholesalePrice,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      useWholesalePrice: useWholesalePrice ?? this.useWholesalePrice,
    );
  }
}
