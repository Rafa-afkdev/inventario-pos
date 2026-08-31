import '../../../inventory/domain/entities/product.dart';

class CartItem {
  final Product product;
  final int quantity;
  final double subtotalUSD;
  final double subtotalVES;

  CartItem({
    required this.product,
    required this.quantity,
    required this.subtotalUSD,
    required this.subtotalVES,
  });

  CartItem copyWith({
    Product? product,
    int? quantity,
    double? subtotalUSD,
    double? subtotalVES,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      subtotalUSD: subtotalUSD ?? this.subtotalUSD,
      subtotalVES: subtotalVES ?? this.subtotalVES,
    );
  }
}
