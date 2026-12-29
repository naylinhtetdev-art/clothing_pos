import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/cart_item.dart';

class InsufficientVariantStockException implements Exception {
  final String productName;
  final String sizeName;
  final String color;
  final int available;
  final int requested;

  const InsufficientVariantStockException({
    required this.productName,
    required this.sizeName,
    required this.color,
    required this.available,
    required this.requested,
  });

  @override
  String toString() {
    return 'Stock မလုံလောက်ပါ: $productName / $sizeName / '
        '$color (ရှိ: $available, လိုအပ်: $requested)';
  }
}

class SaleService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> salesStream(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('sales')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<bool> recordSale({
    required String uid,
    required String saleId,
    required List<CartItem> items,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError.value(
        items,
        'items',
        'A sale needs at least one item.',
      );
    }

    final userDocument = _firestore.collection('users').doc(uid);
    final productCollection = userDocument.collection('products');
    final salesCollection = userDocument.collection('sales');
    final saleReference = salesCollection.doc(saleId);
    final itemsByProduct = <String, List<CartItem>>{};
    for (final item in items) {
      if (item.quantity <= 0) {
        throw ArgumentError.value(
          item.quantity,
          'quantity',
          'Quantity must be positive.',
        );
      }
      itemsByProduct.putIfAbsent(item.productId, () => []).add(item);
    }

    return _firestore.runTransaction<bool>((transaction) async {
      final existingSale = await transaction.get(saleReference);
      if (existingSale.exists) return false;

      final productSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final productId in itemsByProduct.keys) {
        productSnapshots[productId] = await transaction.get(
          productCollection.doc(productId),
        );
      }

      final sizesByProduct = <String, List<Map<String, dynamic>>>{};
      for (final entry in productSnapshots.entries) {
        final snapshot = entry.value;
        if (!snapshot.exists) {
          throw StateError('Product ${entry.key} no longer exists.');
        }
        final data = snapshot.data();
        if (data == null) {
          throw StateError('Product ${entry.key} has no data.');
        }
        var sizes = data['sizes'] is Iterable
            ? _mapList(data['sizes'], 'sizes for product ${entry.key}')
            : <Map<String, dynamic>>[];
        if (sizes.isEmpty && data['designs'] is Iterable) {
          for (final design in _mapList(
            data['designs'],
            'designs for product ${entry.key}',
          )) {
            if (design['sizes'] is Iterable) {
              sizes.addAll(
                _mapList(
                  design['sizes'],
                  'sizes for design in product ${entry.key}',
                ),
              );
            }
          }
        }
        sizesByProduct[entry.key] = sizes;
      }

      for (final item in items) {
        final sizes = sizesByProduct[item.productId]!;
        final sizeIndex = sizes.indexWhere((size) => size['id'] == item.sizeId);
        if (sizeIndex == -1) {
          throw StateError('Selected size ${item.sizeId} no longer exists.');
        }
        final size = sizes[sizeIndex];
        final variants = _mapList(
          size['colorVariants'],
          'variants for size ${item.sizeId}',
        );
        final variantIndex = variants.indexWhere(
          (variant) => variant['id'] == item.variantId,
        );
        if (variantIndex == -1) {
          throw StateError(
            'Selected color variant ${item.variantId} no longer exists.',
          );
        }

        final variant = variants[variantIndex];
        final storedQuantity = variant['stockQuantity'];
        final available = storedQuantity is num
            ? storedQuantity.toInt()
            : variant['inStock'] == true
            ? 1
            : 0;
        if (available < item.quantity) {
          throw InsufficientVariantStockException(
            productName: item.product.itemName,
            sizeName: item.size.size,
            color: item.variant.color,
            available: available,
            requested: item.quantity,
          );
        }

        final remaining = available - item.quantity;
        variant['stockQuantity'] = remaining;
        variant['inStock'] = remaining > 0;
        variant.remove('imageUrl');
        variants[variantIndex] = variant;
        size['colorVariants'] = variants;
        sizes[sizeIndex] = size;
      }

      for (final entry in sizesByProduct.entries) {
        transaction.update(productCollection.doc(entry.key), {
          'sizes': entry.value,
          'designs': FieldValue.delete(),
          'stock': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      final saleItems = items
          .map(
            (item) => {
              'productId': item.productId,
              'sizeId': item.sizeId,
              'variantId': item.variantId,
              'productName': item.product.itemName,
              'size': item.size.size,
              'color': item.variant.color,
              'codeNumber': item.variant.codeNumber,
              'quantity': item.quantity,
              'unitPrice': item.unitPrice,
              'lineTotal': item.total,
            },
          )
          .toList();
      transaction.set(saleReference, {
        'saleId': saleId,
        'total': items.fold<double>(0, (total, item) => total + item.total),
        'itemCount': items.fold<int>(
          0,
          (itemCount, item) => itemCount + item.quantity,
        ),
        'items': saleItems,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  List<Map<String, dynamic>> _mapList(dynamic value, String fieldName) {
    if (value is! Iterable) {
      throw StateError('Invalid product data: $fieldName is missing.');
    }
    return value.map((entry) {
      if (entry is! Map) {
        throw StateError('Invalid product data: $fieldName contains an item.');
      }
      return Map<String, dynamic>.from(entry);
    }).toList();
  }
}
