import 'package:cloud_firestore/cloud_firestore.dart';

import 'design_model.dart';
import 'size_model.dart';

class ProductModel {
  final String id;
  final String itemName;
  final String category;
  final List<SizeModel> sizes;

  ProductModel({
    required this.id,
    required this.itemName,
    this.category = 'General',
    List<SizeModel>? sizes,
    List<DesignModel>? designs,
  }) : sizes = sizes ?? _flattenDesignSizes(designs);

  static List<SizeModel> _flattenDesignSizes(List<DesignModel>? designs) {
    if (designs == null) return const <SizeModel>[];
    return designs.expand((design) => design.sizes).toList();
  }

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    var parsedSizes = _sizeList(map['sizes']);

    if (parsedSizes.isEmpty) {
      parsedSizes = _sizeList(map['sizes']);
    }

    if (parsedSizes.isEmpty && map['designs'] is Iterable) {
      for (final design in (map['designs'] as Iterable).whereType<Map>()) {
        parsedSizes.addAll(
          _sizeList(Map<String, dynamic>.from(design)['sizes']),
        );
      }
    }

    return ProductModel(
      id: map['id'] as String? ?? '',
      itemName: map['itemName'] as String? ?? '',
      category: map['category'] as String? ??
          (map['designs'] is Iterable
              ? _categoryFromLegacyDesigns(map['designs'])
              : 'General'),
      sizes: parsedSizes,
    );
  }

  static List<SizeModel> _sizeList(dynamic data) {
    if (data is! Iterable) return <SizeModel>[];
    return data
        .whereType<Map>()
        .map((size) => SizeModel.fromMap(Map<String, dynamic>.from(size)))
        .toList();
  }

  static String _categoryFromLegacyDesigns(dynamic data) {
    if (data is! Iterable) return 'General';
    for (final design in data.whereType<Map>()) {
      final name = design['name'] as String?;
      if (name != null && name.trim().isNotEmpty) return name.trim();
    }
    return 'General';
  }

  factory ProductModel.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    final map = Map<String, dynamic>.from(data);
    map['id'] = map['id'] as String? ?? snapshot.id;

    if (map['itemName'] == null) {
      map['itemName'] = map['name'] as String? ?? '';
    }

    if (map['sizes'] == null && map['price'] is num) {
      map['sizes'] = <Map<String, dynamic>>[
        {
          'id': '',
          'size': '',
          'price': (map['price'] as num?)?.toDouble() ?? 0,
          'colorVariants': <Map<String, dynamic>>[],
        },
      ];
    }

    return ProductModel.fromMap(map);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'itemName': itemName,
      'category': category,
      'sizes': sizes.map((size) => size.toMap()).toList(),
    };
  }

  String get name => itemName;

  List<DesignModel> get designs => [
    DesignModel(
      id: 'general',
      name: category,
      sizes: sizes,
    ),
  ];

  double get price => sizes.isNotEmpty ? sizes.first.price : 0;

  double get cost => 0;

  int get stock => sizes.fold(
    0,
    (total, size) =>
        total +
        size.colorVariants.fold(
          0,
          (sizeTotal, variant) => sizeTotal + variant.stockQuantity,
        ),
  );
}
