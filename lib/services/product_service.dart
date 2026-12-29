import 'dart:io';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../model/design_model.dart';
import '../model/product_model.dart';
import '../model/product_variant_model.dart';
import '../model/size_model.dart';

class ProductService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, dynamic> _productMap(ProductModel product) {
    final data = product.toMap();
    data['sizes'] = product.sizes
        .map(
          (size) => {
            ...size.toMap(),
            'colorVariants': size.colorVariants
                .map(
                  (variant) => {
                    'id': variant.id,
                    'color': variant.color,
                    'codeNumber': variant.codeNumber,
                    'imageUrl': variant.imageUrl,
                    'inStock': variant.inStock,
                    'stockQuantity': variant.stockQuantity,
                  },
                )
                .toList(),
          },
        )
        .toList();
    data.remove('designs');
    data.remove('stock');
    return data;
  }

  String _safePathSegment(String value) {
    return value.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  Future<Directory> _productImageDirectory({
    required String uid,
    required String productId,
  }) async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    return Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}product_images'
      '${Platform.pathSeparator}${_safePathSegment(uid)}'
      '${Platform.pathSeparator}${_safePathSegment(productId)}',
    );
  }

  Future<Directory> _designImageDirectory({
    required String uid,
    required String productId,
    required String designId,
  }) async {
    final productDirectory = await _productImageDirectory(
      uid: uid,
      productId: productId,
    );
    return Directory(
      '${productDirectory.path}${Platform.pathSeparator}'
      '${_safePathSegment(designId)}',
    );
  }

  Future<Directory> _sizeImageDirectory({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
  }) async {
    final designDirectory = await _designImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
    );
    return Directory(
      '${designDirectory.path}${Platform.pathSeparator}'
      '${_safePathSegment(sizeId)}',
    );
  }

  Future<Directory> _variantImageDirectory({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
  }) async {
    final sizeDirectory = await _sizeImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
      sizeId: sizeId,
    );
    return Directory(
      '${sizeDirectory.path}${Platform.pathSeparator}'
      '${_safePathSegment(variantId)}',
    );
  }

  Future<Directory> _legacySizeImageDirectory({
    required String uid,
    required String productId,
    required String sizeId,
  }) async {
    final productDirectory = await _productImageDirectory(
      uid: uid,
      productId: productId,
    );
    return Directory(
      '${productDirectory.path}${Platform.pathSeparator}'
      '${_safePathSegment(sizeId)}',
    );
  }

  Future<Directory> _legacyVariantImageDirectory({
    required String uid,
    required String productId,
    required String sizeId,
    required String variantId,
  }) async {
    final sizeDirectory = await _legacySizeImageDirectory(
      uid: uid,
      productId: productId,
      sizeId: sizeId,
    );
    return Directory(
      '${sizeDirectory.path}${Platform.pathSeparator}'
      '${_safePathSegment(variantId)}',
    );
  }

  DocumentReference<Map<String, dynamic>> _productDocument(
    String uid,
    String productId,
  ) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(productId);
  }

  Future<ProductModel> _readProduct(String uid, String productId) async {
    final snapshot = await _productDocument(uid, productId).get();
    if (!snapshot.exists) {
      throw StateError('Product $productId does not exist.');
    }
    return ProductModel.fromSnapshot(snapshot);
  }

  Future<void> _saveProduct(
    String uid,
    String productId,
    ProductModel product,
  ) async {
    final data = _productMap(product)..['id'] = productId;
    await _productDocument(uid, productId).update({
      ...data,
      'stock': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  int _findDesignIndex(List<DesignModel> designs, String designId) {
    final index = designs.indexWhere((design) => design.id == designId);
    if (index == -1) {
      throw StateError('Design $designId does not exist.');
    }
    return index;
  }

  int _findSizeIndex(List<SizeModel> sizes, String sizeId) {
    final index = sizes.indexWhere((size) => size.id == sizeId);
    if (index == -1) {
      throw StateError('Size $sizeId does not exist.');
    }
    return index;
  }

  Stream<List<ProductModel>> productsStream(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('products')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(ProductModel.fromSnapshot).toList(),
        );
  }

  Future<Map<String, int>> migrateLegacyProducts({
    required String uid,
    bool apply = false,
  }) async {
    final snapshots = await _firestore
        .collection('users')
        .doc(uid)
        .collection('products')
        .get();

    final backup = <String, dynamic>{};
    final candidateUpdates =
        <String, List<Map<String, dynamic>>>{};
    final candidateReferences =
        <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    var directCount = 0;

    if (apply) {
      final documentsDirectory = await getApplicationDocumentsDirectory();
      final backupDirectory = Directory(
        '${documentsDirectory.path}${Platform.pathSeparator}'
        'migration_backups${Platform.pathSeparator}'
        '${_safePathSegment(uid)}',
      );
      await backupDirectory.create(recursive: true);
    }

    for (final snapshot in snapshots.docs) {
      final data = snapshot.data();
      backup[snapshot.id] = data;

      final directSizes = data['sizes'];
      if (directSizes is Iterable && directSizes.isNotEmpty) {
        directCount++;
        continue;
      }

      final flattenedSizes = <Map<String, dynamic>>[];
      if (data['sizes'] is Iterable) {
        flattenedSizes.addAll(_mapIterable(data['sizes']));
      }
      if (data['designs'] is Iterable) {
        for (final design in _mapIterable(data['designs'])) {
          if (design['sizes'] is Iterable) {
            flattenedSizes.addAll(_mapIterable(design['sizes']));
          }
        }
      }
      if (flattenedSizes.isNotEmpty) {
        candidateUpdates[snapshot.id] = flattenedSizes;
        candidateReferences[snapshot.id] = snapshot;
      }
    }

    if (apply) {
      final documentsDirectory = await getApplicationDocumentsDirectory();
      final backupDirectory = Directory(
        '${documentsDirectory.path}${Platform.pathSeparator}'
        'migration_backups${Platform.pathSeparator}'
        '${_safePathSegment(uid)}',
      );
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      await File(
        '${backupDirectory.path}${Platform.pathSeparator}'
        'products-$timestamp.json',
      ).writeAsString(jsonEncode(backup), flush: true);
      for (final entry in candidateUpdates.entries) {
        await candidateReferences[entry.key]!.reference.update({
          'sizes': entry.value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    return {
      'total': snapshots.docs.length,
      'direct': directCount,
      'candidates': candidateUpdates.length,
      'updated': apply ? candidateUpdates.length : 0,
    };
  }

  Future<int> deleteLegacyProductFields({
    required String uid,
  }) async {
    final snapshots = await _firestore
        .collection('users')
        .doc(uid)
        .collection('products')
        .get();
    var deletedCount = 0;

    for (final snapshot in snapshots.docs) {
      final data = snapshot.data();
      if (data['sizes'] is! Iterable) continue;
      await snapshot.reference.update({
        'designs': FieldValue.delete(),
        'stock': FieldValue.delete(),
      });
      deletedCount++;
    }
    return deletedCount;
  }

  List<Map<String, dynamic>> _mapIterable(dynamic value) {
    if (value is! Iterable) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<String> addProduct({
    required String uid,
    ProductModel? product,
    String? name,
    double? price,
    double? cost,
    int? stock,
    String? category,
  }) async {
    final document = _firestore
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc();
    final legacyName = category?.trim();
    final model =
        product ??
        ProductModel(
          id: document.id,
          itemName: name ?? '',
          designs: [
            DesignModel(
              id: _firestore.collection('_ids').doc().id,
              name: legacyName == null || legacyName.isEmpty
                  ? 'General'
                  : legacyName,
              sizes: [
                SizeModel(
                  id: _firestore.collection('_ids').doc().id,
                  size: '',
                  price: price ?? 0,
                  colorVariants: const [],
                ),
              ],
            ),
          ],
        );

    await document.set({
      ..._productMap(model),
      'id': document.id,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return document.id;
  }

  Future<void> updateProduct({
    required String uid,
    required String productId,
    ProductModel? product,
    String? name,
    double? price,
    double? cost,
    int? stock,
    String? category,
  }) async {
    if (product != null) {
      await _saveProduct(uid, productId, product);
      return;
    }

    final current = await _readProduct(uid, productId);
    var designs = current.designs;
    if (category != null && designs.isNotEmpty) {
      final first = designs.first;
      designs = [
        DesignModel(id: first.id, name: category, sizes: first.sizes),
        ...designs.skip(1),
      ];
    }
    if (price != null && designs.isNotEmpty && designs.first.sizes.isNotEmpty) {
      final firstDesign = designs.first;
      final sizes = [...firstDesign.sizes];
      final firstSize = sizes.first;
      sizes[0] = SizeModel(
        id: firstSize.id,
        size: firstSize.size,
        price: price,
        colorVariants: firstSize.colorVariants,
      );
      designs = [
        DesignModel(id: firstDesign.id, name: firstDesign.name, sizes: sizes),
        ...designs.skip(1),
      ];
    }
    await _saveProduct(
      uid,
      productId,
      ProductModel(
        id: productId,
        itemName: name ?? current.itemName,
        designs: designs,
      ),
    );
  }

  Future<void> deleteProduct({
    required String uid,
    required String productId,
  }) async {
    await _productDocument(uid, productId).delete();
    final imageDirectory = await _productImageDirectory(
      uid: uid,
      productId: productId,
    );
    if (await imageDirectory.exists()) {
      await imageDirectory.delete(recursive: true);
    }
  }

  Future<String> addDesign({
    required String uid,
    required String productId,
    DesignModel? design,
    String? name,
  }) async {
    final current = await _readProduct(uid, productId);
    final generatedId = _firestore.collection('_ids').doc().id;
    final newDesign = design ?? DesignModel(id: generatedId, name: name ?? '');
    final designId = newDesign.id.isEmpty ? generatedId : newDesign.id;

    await _saveProduct(
      uid,
      productId,
      ProductModel(
        id: productId,
        itemName: current.itemName,
        designs: [
          ...current.designs,
          DesignModel(
            id: designId,
            name: newDesign.name,
            sizes: newDesign.sizes,
          ),
        ],
      ),
    );
    return designId;
  }

  Future<void> updateDesign({
    required String uid,
    required String productId,
    required String designId,
    required String name,
  }) async {
    final current = await _readProduct(uid, productId);
    final designs = current.designs
        .map(
          (design) => design.id == designId
              ? DesignModel(id: design.id, name: name, sizes: design.sizes)
              : design,
        )
        .toList();
    _findDesignIndex(current.designs, designId);

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
  }

  Future<void> deleteDesign({
    required String uid,
    required String productId,
    required String designId,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final designs = [...current.designs]..removeAt(designIndex);

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );

    final imageDirectory = await _designImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
    );
    if (await imageDirectory.exists()) {
      await imageDirectory.delete(recursive: true);
    }
    for (final size in design.sizes) {
      final legacyDirectory = await _legacySizeImageDirectory(
        uid: uid,
        productId: productId,
        sizeId: size.id,
      );
      if (await legacyDirectory.exists()) {
        await legacyDirectory.delete(recursive: true);
      }
    }
  }

  Future<String> addSize({
    required String uid,
    required String productId,
    required String designId,
    SizeModel? size,
    String? label,
    double? price,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final generatedId = _firestore.collection('_ids').doc().id;
    final newSize =
        size ??
        SizeModel(
          id: generatedId,
          size: label ?? '',
          price: price ?? 0,
          colorVariants: const [],
        );
    final sizeId = newSize.id.isEmpty ? generatedId : newSize.id;
    final sizes = [
      ...design.sizes,
      SizeModel(
        id: sizeId,
        size: newSize.size,
        price: newSize.price,
        colorVariants: newSize.colorVariants,
      ),
    ];
    final designs = [...current.designs];
    designs[designIndex] = DesignModel(
      id: design.id,
      name: design.name,
      sizes: sizes,
    );

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
    return sizeId;
  }

  Future<void> updateSize({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String size,
    required double price,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final sizeIndex = _findSizeIndex(design.sizes, sizeId);
    final sizes = [...design.sizes];
    final currentSize = sizes[sizeIndex];
    sizes[sizeIndex] = SizeModel(
      id: currentSize.id,
      size: size,
      price: price,
      colorVariants: currentSize.colorVariants,
    );
    final designs = [...current.designs];
    designs[designIndex] = DesignModel(
      id: design.id,
      name: design.name,
      sizes: sizes,
    );

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
  }

  Future<void> deleteSize({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final sizeIndex = _findSizeIndex(design.sizes, sizeId);
    final sizes = [...design.sizes]..removeAt(sizeIndex);
    final designs = [...current.designs];
    designs[designIndex] = DesignModel(
      id: design.id,
      name: design.name,
      sizes: sizes,
    );

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
    final imageDirectory = await _sizeImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
      sizeId: sizeId,
    );
    if (await imageDirectory.exists()) {
      await imageDirectory.delete(recursive: true);
    }
    final legacyDirectory = await _legacySizeImageDirectory(
      uid: uid,
      productId: productId,
      sizeId: sizeId,
    );
    if (await legacyDirectory.exists()) {
      await legacyDirectory.delete(recursive: true);
    }
  }

  Future<String> addVariant({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    ProductVariantModel? variant,
    String? color,
    String? codeNumber,
    String? imageUrl,
    bool? inStock,
    int? stockQuantity,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final sizeIndex = _findSizeIndex(design.sizes, sizeId);
    final size = design.sizes[sizeIndex];
    final generatedId = _firestore.collection('_ids').doc().id;
    final newVariant =
        variant ??
        ProductVariantModel(
          id: generatedId,
          color: color ?? '',
          codeNumber: codeNumber ?? '',
          imageUrl: imageUrl ?? '',
          inStock: inStock ?? ((stockQuantity ?? 1) > 0),
          stockQuantity: stockQuantity,
        );
    final variantId = newVariant.id.isEmpty ? generatedId : newVariant.id;
    final variants = [
      ...size.colorVariants,
      ProductVariantModel(
        id: variantId,
        color: newVariant.color,
        codeNumber: newVariant.codeNumber,
        imageUrl: newVariant.imageUrl,
        stockQuantity: newVariant.stockQuantity,
      ),
    ];
    final sizes = [...design.sizes];
    sizes[sizeIndex] = SizeModel(
      id: size.id,
      size: size.size,
      price: size.price,
      colorVariants: variants,
    );
    final designs = [...current.designs];
    designs[designIndex] = DesignModel(
      id: design.id,
      name: design.name,
      sizes: sizes,
    );

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
    return variantId;
  }

  Future<void> updateVariant({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
    required ProductVariantModel variant,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final sizeIndex = _findSizeIndex(design.sizes, sizeId);
    final size = design.sizes[sizeIndex];
    final variantIndex = size.colorVariants.indexWhere(
      (item) => item.id == variantId,
    );
    if (variantIndex == -1) {
      throw StateError('Variant $variantId does not exist.');
    }
    final variants = [...size.colorVariants];
    variants[variantIndex] = ProductVariantModel(
      id: variantId,
      color: variant.color,
      codeNumber: variant.codeNumber,
      imageUrl: variant.imageUrl,
      stockQuantity: variant.stockQuantity,
    );
    final sizes = [...design.sizes];
    sizes[sizeIndex] = SizeModel(
      id: size.id,
      size: size.size,
      price: size.price,
      colorVariants: variants,
    );
    final designs = [...current.designs];
    designs[designIndex] = DesignModel(
      id: design.id,
      name: design.name,
      sizes: sizes,
    );

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
  }

  Future<void> deleteVariant({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
  }) async {
    final current = await _readProduct(uid, productId);
    final designIndex = _findDesignIndex(current.designs, designId);
    final design = current.designs[designIndex];
    final sizeIndex = _findSizeIndex(design.sizes, sizeId);
    final size = design.sizes[sizeIndex];
    final variantIndex = size.colorVariants.indexWhere(
      (variant) => variant.id == variantId,
    );
    if (variantIndex == -1) {
      throw StateError('Variant $variantId does not exist.');
    }
    final variants = [...size.colorVariants]..removeAt(variantIndex);
    final sizes = [...design.sizes];
    sizes[sizeIndex] = SizeModel(
      id: size.id,
      size: size.size,
      price: size.price,
      colorVariants: variants,
    );
    final designs = [...current.designs];
    designs[designIndex] = DesignModel(
      id: design.id,
      name: design.name,
      sizes: sizes,
    );

    await _saveProduct(
      uid,
      productId,
      ProductModel(id: productId, itemName: current.itemName, designs: designs),
    );
    final imageDirectory = await _variantImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
      sizeId: sizeId,
      variantId: variantId,
    );
    if (await imageDirectory.exists()) {
      await imageDirectory.delete(recursive: true);
    }
    final legacyDirectory = await _legacyVariantImageDirectory(
      uid: uid,
      productId: productId,
      sizeId: sizeId,
      variantId: variantId,
    );
    if (await legacyDirectory.exists()) {
      await legacyDirectory.delete(recursive: true);
    }
  }

  Future<String> uploadVariantImage({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
    required Uint8List bytes,
    String fileName = 'image.jpg',
  }) async {
    final extension = fileName.contains('.')
        ? fileName.split('.').last.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        : 'jpg';
    final directory = await _variantImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
      sizeId: sizeId,
      variantId: variantId,
    );
    await directory.create(recursive: true);
    for (final existingFile in directory.listSync().whereType<File>()) {
      await existingFile.delete();
    }

    final imageFile = File(
      '${directory.path}${Platform.pathSeparator}'
      'image.${extension.isEmpty ? 'jpg' : extension}',
    );
    await imageFile.writeAsBytes(bytes, flush: true);
    return imageFile.path;
  }

  Future<File?> getVariantImageFile({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
  }) async {
    final directory = await _variantImageDirectory(
      uid: uid,
      productId: productId,
      designId: designId,
      sizeId: sizeId,
      variantId: variantId,
    );
    if (await directory.exists()) {
      final files = await directory
          .list()
          .where((entity) => entity is File)
          .toList();
      if (files.isNotEmpty) return files.first as File;
    }

    final oldDirectory = await _legacyVariantImageDirectory(
      uid: uid,
      productId: productId,
      sizeId: sizeId,
      variantId: variantId,
    );
    if (!await oldDirectory.exists()) return null;
    final legacyFiles = await oldDirectory
        .list()
        .where((entity) => entity is File)
        .toList();
    return legacyFiles.isEmpty ? null : legacyFiles.first as File;
  }
}
