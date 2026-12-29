import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../model/design_model.dart';
import '../model/product_model.dart';
import '../model/product_variant_model.dart';
import '../model/size_model.dart';
import '../services/product_service.dart';

class ProductProvider extends ChangeNotifier {
  ProductProvider({ProductService? productService})
    : _productService = productService ?? ProductService();

  final ProductService _productService;
  List<ProductModel> _products = [];
  StreamSubscription<List<ProductModel>>? _subscription;
  bool _isLoading = false;
  int _activeMutations = 0;
  Object? _error;
  int _streamGeneration = 0;
  String _searchText = '';
  String _selectedCategory = 'All';
  String _selectedProductName = 'All';

  List<ProductModel> get products => List.unmodifiable(_products);
  bool get isLoading => _isLoading;
  bool get isMutating => _activeMutations > 0;
  Object? get error => _error;
  String? get errorMessage => _error?.toString();
  String get selectedCategory => _selectedCategory;
  String get selectedProductName => _selectedProductName;
  String get searchText => _searchText;

  List<String> get productNames {
    final names = <String>{'All'};
    for (final product in _products) {
      final name = product.itemName.trim();
      if (name.isNotEmpty) names.add(name);
    }
    return names.toList();
  }

  List<ProductModel> get homeFilteredProducts {
    final query = _searchText.trim().toLowerCase();
    return _products.where((product) {
      final matchesName =
          _selectedProductName == 'All' ||
          product.itemName == _selectedProductName;
      final matchesSearch =
          query.isEmpty ||
          product.itemName.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query) ||
          product.sizes.any(
            (size) =>
                size.size.toLowerCase().contains(query) ||
                size.colorVariants.any(
                  (variant) =>
                      variant.color.toLowerCase().contains(query) ||
                      variant.codeNumber.toLowerCase().contains(query),
                ),
          );
      return matchesName && matchesSearch;
    }).toList();
  }

  List<ProductModel> get filteredProducts {
    final query = _searchText.toLowerCase();
    return _products.where((product) {
      final matchesSearch =
          product.itemName.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query) ||
          product.sizes.any(
            (size) =>
                size.size.toLowerCase().contains(query) ||
                size.colorVariants.any(
                  (variant) =>
                      variant.color.toLowerCase().contains(query) ||
                      variant.codeNumber.toLowerCase().contains(query),
                ),
          );
      final matchesCategory =
          _selectedCategory == 'All' ||
          product.category == _selectedCategory ||
          (_selectedCategory == 'General' && product.category.isEmpty);
      return matchesSearch && matchesCategory;
    }).toList();
  }

  List<String> get categories {
    final values = <String>{'All'};
    for (final product in _products) {
      values.add(
        product.category.trim().isEmpty ? 'General' : product.category,
      );
    }
    return values.toList();
  }

  void start(String uid) {
    _streamGeneration++;
    final generation = _streamGeneration;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _products = [];
    _error = null;
    _isLoading = true;
    notifyListeners();

    try {
      _subscription = _productService
          .productsStream(uid)
          .listen(
            (products) {
              if (generation != _streamGeneration) return;
              _products = products;
              if (!productNames.contains(_selectedProductName)) {
                _selectedProductName = 'All';
              }
              _isLoading = false;
              _error = null;
              notifyListeners();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (generation != _streamGeneration) return;
              _error = error;
              _isLoading = false;
              notifyListeners();
            },
          );
    } catch (error) {
      if (generation != _streamGeneration) return;
      _error = error;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<T> _runMutation<T>(Future<T> Function() action) async {
    _activeMutations++;
    _error = null;
    notifyListeners();
    try {
      return await action();
    } catch (error) {
      _error = error;
      rethrow;
    } finally {
      _activeMutations--;
      notifyListeners();
    }
  }

  Future<String> addProduct({
    required String uid,
    ProductModel? product,
    String? name,
    double? price,
    double? cost,
    int? stock,
    String? category,
  }) {
    return _runMutation(
      () => _productService.addProduct(
        uid: uid,
        product: product,
        name: name,
        price: price,
        cost: cost,
        stock: stock,
        category: category,
      ),
    );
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
  }) {
    return _runMutation(
      () => _productService.updateProduct(
        uid: uid,
        productId: productId,
        product: product,
        name: name,
        price: price,
        cost: cost,
        stock: stock,
        category: category,
      ),
    );
  }

  Future<void> deleteProduct({required String uid, required String productId}) {
    return _runMutation(
      () => _productService.deleteProduct(uid: uid, productId: productId),
    );
  }

  Future<String> addDesign({
    required String uid,
    required String productId,
    DesignModel? design,
    String? name,
  }) {
    return _runMutation(
      () => _productService.addDesign(
        uid: uid,
        productId: productId,
        design: design,
        name: name,
      ),
    );
  }

  Future<void> updateDesign({
    required String uid,
    required String productId,
    required String designId,
    required String name,
  }) {
    return _runMutation(
      () => _productService.updateDesign(
        uid: uid,
        productId: productId,
        designId: designId,
        name: name,
      ),
    );
  }

  Future<void> deleteDesign({
    required String uid,
    required String productId,
    required String designId,
  }) {
    return _runMutation(
      () => _productService.deleteDesign(
        uid: uid,
        productId: productId,
        designId: designId,
      ),
    );
  }

  Future<String> addSize({
    required String uid,
    required String productId,
    required String designId,
    SizeModel? size,
    String? label,
    double? price,
  }) {
    return _runMutation(
      () => _productService.addSize(
        uid: uid,
        productId: productId,
        designId: designId,
        size: size,
        label: label,
        price: price,
      ),
    );
  }

  Future<void> updateSize({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String size,
    required double price,
  }) {
    return _runMutation(
      () => _productService.updateSize(
        uid: uid,
        productId: productId,
        designId: designId,
        sizeId: sizeId,
        size: size,
        price: price,
      ),
    );
  }

  Future<void> deleteSize({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
  }) {
    return _runMutation(
      () => _productService.deleteSize(
        uid: uid,
        productId: productId,
        designId: designId,
        sizeId: sizeId,
      ),
    );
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
  }) {
    return _runMutation(
      () => _productService.addVariant(
        uid: uid,
        productId: productId,
        designId: designId,
        sizeId: sizeId,
        variant: variant,
        color: color,
        codeNumber: codeNumber,
        imageUrl: imageUrl,
        inStock: inStock,
        stockQuantity: stockQuantity,
      ),
    );
  }

  Future<void> updateVariant({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
    required ProductVariantModel variant,
  }) {
    return _runMutation(
      () => _productService.updateVariant(
        uid: uid,
        productId: productId,
        designId: designId,
        sizeId: sizeId,
        variantId: variantId,
        variant: variant,
      ),
    );
  }

  Future<void> deleteVariant({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
  }) {
    return _runMutation(
      () => _productService.deleteVariant(
        uid: uid,
        productId: productId,
        designId: designId,
        sizeId: sizeId,
        variantId: variantId,
      ),
    );
  }

  Future<Map<String, int>> migrateLegacyProducts({
    required String uid,
    bool apply = false,
  }) {
    return _runMutation(
      () => _productService.migrateLegacyProducts(uid: uid, apply: apply),
    );
  }

  Future<int> deleteLegacyProductFields({required String uid}) {
    return _runMutation(
      () => _productService.deleteLegacyProductFields(uid: uid),
    );
  }

  Future<String> uploadVariantImage({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
    required Uint8List bytes,
    String fileName = 'image.jpg',
  }) {
    return _runMutation(
      () => _productService.uploadVariantImage(
        uid: uid,
        productId: productId,
        designId: designId,
        sizeId: sizeId,
        variantId: variantId,
        bytes: bytes,
        fileName: fileName,
      ),
    );
  }

  Future<File?> getVariantImageFile({
    required String uid,
    required String productId,
    required String designId,
    required String sizeId,
    required String variantId,
  }) {
    return _productService.getVariantImageFile(
      uid: uid,
      productId: productId,
      designId: designId,
      sizeId: sizeId,
      variantId: variantId,
    );
  }

  void clearProducts() {
    _streamGeneration++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _products = [];
    _searchText = '';
    _selectedCategory = 'All';
    _selectedProductName = 'All';
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  void search(String value) {
    _searchText = value;
    notifyListeners();
  }

  void selectCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void selectProductName(String name) {
    _selectedProductName = productNames.contains(name) ? name : 'All';
    notifyListeners();
  }

  @override
  void dispose() {
    _streamGeneration++;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
