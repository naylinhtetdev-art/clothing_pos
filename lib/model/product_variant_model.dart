class ProductVariantModel {
  final String id;
  final String color;
  final String codeNumber;
  final String imageUrl;
  final int stockQuantity;

  const ProductVariantModel({
    required this.id,
    required this.color,
    required this.codeNumber,
    required this.imageUrl,
    bool? inStock,
    int? stockQuantity,
  }) : stockQuantity =
           stockQuantity ?? ((inStock ?? false) ? 1 : 0);

  bool get inStock => stockQuantity > 0;

  factory ProductVariantModel.fromMap(Map<String, dynamic> map) {
    final stockQuantity = map['stockQuantity'];
    return ProductVariantModel(
      id: map['id'] as String? ?? '',
      color: map['color'] as String? ?? '',
      codeNumber: map['codeNumber'] as String? ?? '',
      imageUrl: map['imageUrl'] as String? ?? '',
      inStock: map['inStock'] as bool? ?? false,
      stockQuantity: stockQuantity is num ? stockQuantity.toInt() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'color': color,
      'codeNumber': codeNumber,
      'imageUrl': imageUrl,
      'inStock': inStock,
      'stockQuantity': stockQuantity,
    };
  }
}
