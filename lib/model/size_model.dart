import 'product_variant_model.dart';

class SizeModel {
  final String id;
  final String size;
  final double price;
  final List<ProductVariantModel> colorVariants;

  const SizeModel({
    required this.id,
    required this.size,
    required this.price,
    required this.colorVariants,
  });

  factory SizeModel.fromMap(Map<String, dynamic> map) {
    final variants = map['colorVariants'];
    return SizeModel(
      id: map['id'] as String? ?? '',
      size: map['size'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0,
      colorVariants: variants is Iterable
          ? variants
                .whereType<Map>()
                .map(
                  (variant) => ProductVariantModel.fromMap(
                    Map<String, dynamic>.from(variant),
                  ),
                )
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'size': size,
      'price': price,
      'colorVariants': colorVariants
          .map((variant) => variant.toMap())
          .toList(),
    };
  }
}
