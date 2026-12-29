import 'package:clothing_pos/model/product_model.dart';
import 'package:clothing_pos/model/product_variant_model.dart';
import 'package:clothing_pos/model/size_model.dart';
import 'package:clothing_pos/providers/cart_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CartProvider variant lines', () {
    final product = ProductModel(
      id: 'product-1',
      itemName: 'T-shirt',
      sizes: [],
    );
    const size = SizeModel(
      id: 'size-1',
      size: 'M',
      price: 12000,
      colorVariants: [],
    );
    const red = ProductVariantModel(
      id: 'red',
      color: 'Red',
      codeNumber: 'R-01',
      imageUrl: '',
      stockQuantity: 2,
    );
    const blue = ProductVariantModel(
      id: 'blue',
      color: 'Blue',
      codeNumber: 'B-01',
      imageUrl: '',
      stockQuantity: 1,
    );

    test(
      'keeps variant selections separate and enforces available quantity',
      () {
        final cart = CartProvider();

        expect(
          cart.addVariant(product: product, size: size, variant: red),
          isTrue,
        );
        final checkoutId = cart.checkoutId;
        expect(
          cart.addVariant(product: product, size: size, variant: red),
          isTrue,
        );
        expect(
          cart.addVariant(product: product, size: size, variant: red),
          isFalse,
        );
        expect(
          cart.addVariant(product: product, size: size, variant: blue),
          isTrue,
        );

        expect(cart.items, hasLength(2));
        expect(cart.items.map((item) => item.variantId), ['red', 'blue']);
        expect(cart.items.map((item) => item.quantity), [2, 1]);
        expect(cart.total, 36000);
        expect(cart.totalQuantity, 3);
        expect(cart.checkoutId, isNot(checkoutId));
      },
    );

    test('keeps checkout ID stable until cart contents change', () {
      final cart = CartProvider();
      final first = cart.checkoutId;

      expect(cart.checkoutId, first);
      cart.addVariant(product: product, size: size, variant: red);

      expect(cart.checkoutId, isNot(first));
    });

    test(
      'blocks out-of-stock variants and quantity increases beyond stock',
      () {
        final cart = CartProvider();
        const outOfStock = ProductVariantModel(
          id: 'out-of-stock',
          color: 'Black',
          codeNumber: 'BK-01',
          imageUrl: '',
          stockQuantity: 0,
        );

        expect(
          cart.addVariant(product: product, size: size, variant: outOfStock),
          isFalse,
        );
        expect(
          cart.addVariant(product: product, size: size, variant: blue),
          isTrue,
        );
        expect(
          cart.quantityForVariant(
            productId: product.id,
            sizeId: size.id,
            variantId: blue.id,
          ),
          1,
        );
        expect(cart.increaseQuantity(cart.items.single), isFalse);
        expect(cart.items.single.quantity, 1);
      },
    );
  });
}
