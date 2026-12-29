import 'package:clothing_pos/model/product_variant_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProductVariantModel stock quantity', () {
    test('maps legacy inStock data to one or zero units', () {
      final inStock = ProductVariantModel.fromMap({
        'id': 'variant-1',
        'color': 'Black',
        'codeNumber': 'BK-1',
        'inStock': true,
      });
      final outOfStock = ProductVariantModel.fromMap({
        'id': 'variant-2',
        'color': 'White',
        'codeNumber': 'WH-1',
        'inStock': false,
      });

      expect(inStock.stockQuantity, 1);
      expect(inStock.inStock, isTrue);
      expect(outOfStock.stockQuantity, 0);
      expect(outOfStock.inStock, isFalse);
    });

    test('keeps availability flag synchronized with quantity', () {
      const variant = ProductVariantModel(
        id: 'variant-1',
        color: 'Black',
        codeNumber: 'BK-1',
        imageUrl: '',
        stockQuantity: 4,
      );

      expect(variant.inStock, isTrue);
      expect(variant.toMap()['stockQuantity'], 4);
      expect(variant.toMap()['inStock'], isTrue);
    });
  });
}
