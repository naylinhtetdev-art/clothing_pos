import 'package:clothing_pos/model/product_model.dart';
import 'package:clothing_pos/model/size_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProductModel design-scoped sizes', () {
    test('round-trips direct product sizes', () {
      final product = ProductModel(
        id: 'product-1',
        itemName: 'T-shirt',
        category: 'Striped',
        sizes: [
          SizeModel(id: 'size-1', size: 'M', price: 12000, colorVariants: []),
        ],
      );

      final restored = ProductModel.fromMap(product.toMap());

      expect(restored.sizes.single.size, 'M');
      expect(restored.sizes.single.price, 12000);
    });

    test('migrates legacy product sizes', () {
      final restored = ProductModel.fromMap({
        'id': 'product-1',
        'itemName': 'T-shirt',
        'designs': [
          {'id': 'design-1', 'name': 'Striped'},
          {'id': 'design-2', 'name': 'Plain'},
        ],
        'sizes': [
          {'id': 'size-1', 'size': 'L', 'price': 15000, 'colorVariants': []},
        ],
      });

      expect(restored.sizes.single.size, 'L');
    });
  });
}
