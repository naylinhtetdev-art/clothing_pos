import 'dart:math';

import 'package:flutter/foundation.dart';

import '../model/cart_item.dart';
import '../model/product_model.dart';
import '../model/product_variant_model.dart';
import '../model/size_model.dart';

class CartProvider extends ChangeNotifier {
  final List<CartItem> _items = [];
  String? _checkoutId;

  List<CartItem> get items => List.unmodifiable(_items);

  String get checkoutId => _checkoutId ??= _createCheckoutId();

  int get totalQuantity => _items.fold(0, (sum, item) => sum + item.quantity);

  double get total => _items.fold(0, (sum, item) => sum + item.total);

  int quantityForVariant({
    required String productId,
    required String sizeId,
    required String variantId,
  }) {
    final index = _items.indexWhere(
      (item) =>
          item.productId == productId &&
          item.sizeId == sizeId &&
          item.variantId == variantId,
    );
    return index == -1 ? 0 : _items[index].quantity;
  }

  bool addVariant({
    required ProductModel product,
    required SizeModel size,
    required ProductVariantModel variant,
  }) {
    final index = _items.indexWhere(
      (item) =>
          item.productId == product.id &&
          item.sizeId == size.id &&
          item.variantId == variant.id,
    );
    final currentQuantity = index == -1 ? 0 : _items[index].quantity;
    if (variant.stockQuantity <= currentQuantity) return false;

    if (index == -1) {
      _items.add(CartItem(product: product, size: size, variant: variant));
    } else {
      _items[index].quantity++;
    }
    _checkoutId = null;
    notifyListeners();
    return true;
  }

  bool increaseQuantity(CartItem item) {
    final index = _items.indexWhere(
      (cartItem) => cartItem.lineId == item.lineId,
    );
    if (index == -1 || _items[index].quantity >= item.variant.stockQuantity) {
      return false;
    }
    _items[index].quantity++;
    _checkoutId = null;
    notifyListeners();
    return true;
  }

  void decreaseQuantity(CartItem item) {
    final index = _items.indexWhere(
      (cartItem) => cartItem.lineId == item.lineId,
    );
    if (index == -1) return;
    if (_items[index].quantity <= 1) {
      _items.removeAt(index);
    } else {
      _items[index].quantity--;
    }
    _checkoutId = null;
    notifyListeners();
  }

  void removeItem(CartItem item) {
    final previousLength = _items.length;
    _items.removeWhere((cartItem) => cartItem.lineId == item.lineId);
    if (_items.length != previousLength) _checkoutId = null;
    notifyListeners();
  }

  void removeProduct(String productId) {
    final previousLength = _items.length;
    _items.removeWhere((item) => item.productId == productId);
    if (_items.length != previousLength) _checkoutId = null;
    notifyListeners();
  }

  void clearCart() {
    _items.clear();
    _checkoutId = null;
    notifyListeners();
  }

  String _createCheckoutId() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }
}
