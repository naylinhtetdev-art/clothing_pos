import 'product_model.dart';
import 'product_variant_model.dart';
import 'size_model.dart';

class CartItem {
  final String productId;
  final String sizeId;
  final String variantId;
  final ProductModel product;
  final SizeModel size;
  final ProductVariantModel variant;
  final double unitPrice;
  int quantity;

  CartItem({
    required this.product,
    required this.size,
    required this.variant,
    this.quantity = 1,
  }) : productId = product.id,
       sizeId = size.id,
       variantId = variant.id,
       unitPrice = size.price;

  String get lineId => '$productId::$sizeId::$variantId';

  double get total => unitPrice * quantity;
}
