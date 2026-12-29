import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../model/product_model.dart';
import '../model/product_variant_model.dart';
import '../model/size_model.dart';
import '../providers/product_provider.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('လုပ်ဆောင်မှု မအောင်မြင်ပါ: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<String?> _showNameDialog({
    required String title,
    required String label,
    String initialValue = '',
    String? secondaryLabel,
    String? secondaryInitialValue,
    String? secondarySuffix,
    bool secondaryNumber = false,
  }) async {
    final formKey = GlobalKey<FormState>();
    var fieldValue = initialValue;
    var secondaryValue = secondaryInitialValue ?? '';

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: initialValue,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: label,
                      border: const OutlineInputBorder(),
                    ),
                    onSaved: (value) => fieldValue = value!.trim(),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'ဤအကွက်ကို ဖြည့်ပါ'
                        : null,
                  ),
                  if (secondaryLabel != null) ...[
                    const SizedBox(height: 16),
                    TextFormField(
                      initialValue: secondaryInitialValue,
                      keyboardType: secondaryNumber
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : TextInputType.text,
                      decoration: InputDecoration(
                        labelText: secondaryLabel,
                        suffixText: secondarySuffix,
                        border: const OutlineInputBorder(),
                      ),
                      onSaved: (value) => secondaryValue = value!.trim(),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'ဤအကွက်ကို ဖြည့်ပါ';
                        }
                        if (secondaryNumber &&
                            double.tryParse(value.trim()) == null) {
                          return 'မှန်ကန်သော ဈေးနှုန်းကို ထည့်ပါ';
                        }
                        return null;
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () {
              final form = formKey.currentState;
              if (form == null || !form.validate()) return;
              form.save();
              final result = secondaryLabel == null
                  ? fieldValue
                  : '$fieldValue\n$secondaryValue';
              Navigator.pop(dialogContext, result);
            },
            child: const Text('သိမ်းမည်'),
          ),
        ],
      ),
    );
  }

  Future<void> _editProduct(
    ProductProvider provider, {
    ProductModel? product,
  }) async {
    final uid = _uid;
    if (uid == null) return;

    final result = await _showNameDialog(
      title: product == null ? 'Product အသစ်' : 'Product ပြင်ဆင်ရန်',
      label: 'Item Name',
      initialValue: product?.itemName ?? '',
    );
    if (!mounted || result == null) return;

    final updatedProduct = ProductModel(
      id: product?.id ?? '',
      itemName: result,
      category: product?.category ?? 'General',
      sizes: product?.sizes ?? const [],
    );

    await _runAction(() async {
      if (product == null) {
        await provider.addProduct(uid: uid, product: updatedProduct);
      } else {
        await provider.updateProduct(
          uid: uid,
          productId: product.id,
          product: updatedProduct,
        );
      }
    });
  }

  Future<void> _editSize(
    ProductProvider provider,
    ProductModel product, {
    SizeModel? size,
  }) async {
    final uid = _uid;
    if (uid == null) return;

    final result = await _showNameDialog(
      title: size == null ? 'Size အသစ်' : 'Size ပြင်ဆင်ရန်',
      label: 'Size',
      initialValue: size?.size ?? '',
      secondaryLabel: 'Price',
      secondaryInitialValue: size?.price.toString() ?? '',
      secondarySuffix: 'MMK',
      secondaryNumber: true,
    );
    if (!mounted || result == null) return;

    final values = result.split('\n');
    final sizeName = values.first;
    final price = double.parse(values.last);
    await _runAction(() async {
      if (size == null) {
        await provider.addSize(
          uid: uid,
          productId: product.id,
          designId: 'general',
          label: sizeName,
          price: price,
        );
      } else {
        await provider.updateSize(
          uid: uid,
          productId: product.id,
          designId: 'general',
          sizeId: size.id,
          size: sizeName,
          price: price,
        );
      }
    });
  }

  Future<void> _editVariant(
    ProductProvider provider,
    ProductModel product,
    SizeModel size, {
    ProductVariantModel? variant,
  }) async {
    final uid = _uid;
    if (uid == null) return;

    final formKey = GlobalKey<FormState>();
    final colorController = TextEditingController(text: variant?.color ?? '');
    final codeController = TextEditingController(
      text: variant?.codeNumber ?? '',
    );
    final stockController = TextEditingController(
      text: (variant?.stockQuantity ?? 1).toString(),
    );
    Uint8List? selectedImageBytes;
    String selectedFileName = 'image.jpg';

    try {
      final result = await showDialog<(String, String, int)>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            variant == null ? 'Color Variant အသစ်' : 'Variant ပြင်ဆင်ရန်',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: colorController,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Color',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Color ထည့်ပါ'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: codeController,
                      decoration: const InputDecoration(
                        labelText: 'Code Number',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Code Number ထည့်ပါ'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: stockController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Stock Quantity',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final quantity = int.tryParse(value ?? '');
                        if (quantity == null || quantity < 0) {
                          return 'Stock အရေအတွက်ကို 0 သို့မဟုတ် အထက်ထည့်ပါ';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 85,
                        );
                        if (picked == null) return;
                        selectedImageBytes = await picked.readAsBytes();
                        selectedFileName = picked.name;
                      },
                      icon: const Icon(Icons.image_outlined),
                      label: const Text('Phone မှ Image ရွေးရန်'),
                    ),
                    if (variant != null)
                      Text(
                        'လက်ရှိသိမ်းထားသော ပုံကို ဆက်လက်အသုံးပြုမည်။',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('မလုပ်တော့ပါ'),
            ),
            FilledButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.pop(dialogContext, (
                  colorController.text.trim(),
                  codeController.text.trim(),
                  int.parse(stockController.text.trim()),
                ));
              },
              child: const Text('သိမ်းမည်'),
            ),
          ],
        ),
      );
      if (!mounted || result == null) return;

      await _runAction(() async {
        if (variant == null) {
          final variantId = await provider.addVariant(
            uid: uid,
            productId: product.id,
            designId: 'general',
            sizeId: size.id,
            color: result.$1,
            codeNumber: result.$2,
            stockQuantity: result.$3,
          );
          if (selectedImageBytes != null) {
            final imageUrl = await provider.uploadVariantImage(
              uid: uid,
              productId: product.id,
              designId: 'general',
              sizeId: size.id,
              variantId: variantId,
              bytes: selectedImageBytes!,
              fileName: selectedFileName,
            );
            await provider.updateVariant(
              uid: uid,
              productId: product.id,
              designId: 'general',
              sizeId: size.id,
              variantId: variantId,
              variant: ProductVariantModel(
                id: variantId,
                color: result.$1,
                codeNumber: result.$2,
                imageUrl: imageUrl,
                stockQuantity: result.$3,
              ),
            );
          }
        } else {
          var imageUrl = variant.imageUrl;
          if (selectedImageBytes != null) {
            imageUrl = await provider.uploadVariantImage(
              uid: uid,
              productId: product.id,
              designId: 'general',
              sizeId: size.id,
              variantId: variant.id,
              bytes: selectedImageBytes!,
              fileName: selectedFileName,
            );
          }
          await provider.updateVariant(
            uid: uid,
            productId: product.id,
            designId: 'general',
            sizeId: size.id,
            variantId: variant.id,
            variant: ProductVariantModel(
              id: variant.id,
              color: result.$1,
              codeNumber: result.$2,
              imageUrl: imageUrl,
              stockQuantity: result.$3,
            ),
          );
        }
      });
    } finally {
      colorController.dispose();
      codeController.dispose();
      stockController.dispose();
    }
  }

  Future<void> _confirmDelete({
    required String title,
    required String message,
    required Future<void> Function() onDelete,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ဖျက်မည်'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await _runAction(onDelete);
  }

  Widget _imageForVariant(
    ProductProvider provider,
    String uid,
    ProductModel product,
    SizeModel size,
    ProductVariantModel variant,
    double imageSize,
  ) {
    return FutureBuilder<File?>(
      future: provider.getVariantImageFile(
        uid: uid,
        productId: product.id,
        designId: 'general',
        sizeId: size.id,
        variantId: variant.id,
      ),
      builder: (context, snapshot) {
        final image = snapshot.data;
        if (image == null || !image.existsSync()) {
          return Container(
            width: imageSize,
            height: imageSize,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.image_outlined,
              size: 32,
              color: Theme.of(context).colorScheme.onSecondaryContainer,
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(
            image,
            width: imageSize,
            height: imageSize,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: imageSize,
              height: imageSize,
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Icon(
                Icons.broken_image_outlined,
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _productTile(
    BuildContext context,
    ProductProvider provider,
    String uid,
    ProductModel product,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        key: PageStorageKey<String>('product-${product.id}'),
        controlAffinity: ListTileControlAffinity.leading,
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(
            Icons.inventory_2_outlined,
            color: colors.onPrimaryContainer,
          ),
        ),
        title: Text(
          product.itemName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${product.sizes.length} sizes'),
        trailing: _actions(
          onEdit: () => _editProduct(provider, product: product),
          onDelete: () => _confirmDelete(
            title: 'Product ဖျက်ရန်',
            message: '"${product.itemName}" ကို ဖျက်မှာ သေချာပါသလား?',
            onDelete: () =>
                provider.deleteProduct(uid: uid, productId: product.id),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              children: [
                for (final size in product.sizes)
                  _sizeTile(context, provider, uid, product, size),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _editSize(provider, product),
                    icon: const Icon(Icons.add),
                    label: const Text('Size ထည့်ရန်'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sizeTile(
    BuildContext context,
    ProductProvider provider,
    String uid,
    ProductModel product,
    SizeModel size,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.surface,
      child: ExpansionTile(
        key: PageStorageKey<String>('size-${product.id}-${size.id}'),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          size.size,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text('${size.price.toStringAsFixed(0)} MMK'),
        trailing: _actions(
          compact: true,
          onEdit: () => _editSize(provider, product, size: size),
          onDelete: () => _confirmDelete(
            title: 'Size ဖျက်ရန်',
            message: '"${size.size}" size ကို ဖျက်မှာ သေချာပါသလား?',
            onDelete: () => provider.deleteSize(
              uid: uid,
              productId: product.id,
              designId: 'general',
              sizeId: size.id,
            ),
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Column(
              children: [
                for (final variant in size.colorVariants)
                  _variantTile(provider, uid, product, size, variant),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _editVariant(provider, product, size),
                    icon: const Icon(Icons.add),
                    label: const Text('Color Variant ထည့်ရန်'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _variantTile(
    ProductProvider provider,
    String uid,
    ProductModel product,
    SizeModel size,
    ProductVariantModel variant,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final imageSize = constraints.maxWidth < 360 ? 72.0 : 80.0;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: imageSize,
                  height: imageSize,
                  child: _imageForVariant(
                    provider,
                    uid,
                    product,
                    size,
                    variant,
                    imageSize,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Code No - ${variant.codeNumber}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Color - ${variant.color}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'In Stock - ${variant.stockQuantity}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          color: variant.stockQuantity > 0
                              ? colors.primary
                              : colors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Variant actions',
                  padding: EdgeInsets.zero,
                  onSelected: (action) {
                    if (action == 'edit') {
                      _editVariant(provider, product, size, variant: variant);
                    } else {
                      _confirmDelete(
                        title: 'Variant ဖျက်ရန်',
                        message:
                            '"${variant.color}" variant ကို ဖျက်မှာ သေချာပါသလား?',
                        onDelete: () => provider.deleteVariant(
                          uid: uid,
                          productId: product.id,
                          designId: 'general',
                          sizeId: size.id,
                          variantId: variant.id,
                        ),
                      );
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('ပြင်ဆင်ရန်')),
                    PopupMenuItem(value: 'delete', child: Text('ဖျက်ရန်')),
                  ],
                  icon: const Icon(Icons.more_vert),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _actions({
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    bool compact = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: compact ? VisualDensity.compact : null,
          tooltip: 'ပြင်ဆင်ရန်',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(
          visualDensity: compact ? VisualDensity.compact : null,
          tooltip: 'ဖျက်ရန်',
          onPressed: onDelete,
          icon: Icon(
            Icons.delete_outline,
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ],
    );
  }

  Future<void> _runProductMigration(ProductProvider provider) async {
    final uid = _uid;
    if (uid == null) return;

    final dryRun = await provider.migrateLegacyProducts(uid: uid, apply: false);
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Legacy Product Migration'),
        content: Text(
          'Total: ${dryRun['total']}\n'
          'Direct sizes: ${dryRun['direct']}\n'
          'Migration candidates: ${dryRun['candidates']}\n\n'
          'Backup ကို app documents ထဲသိမ်းပြီး migration လုပ်မည်။ '
          'အောင်မြင်သည့်နောက် legacy designs/stock fields ကို ဖျက်မည်။',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('မလုပ်တော့ပါ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Backup & Migrate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _runAction(() async {
      final result = await provider.migrateLegacyProducts(
        uid: uid,
        apply: true,
      );
      if (result['updated'] != result['candidates']) {
        throw StateError(
          'Migration verification failed: '
          '${result['updated']} / ${result['candidates']} updated.',
        );
      }
      final deleted = await provider.deleteLegacyProductFields(uid: uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Migration complete: ${result['updated']} documents, '
            '$deleted cleanup documents.',
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final uid = _uid;
    final colors = Theme.of(context).colorScheme;
    final horizontalPadding = MediaQuery.sizeOf(context).width < 600
        ? 16.0
        : 28.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Products Management'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Migrate legacy products',
            onPressed: () => _runProductMigration(provider),
            icon: const Icon(Icons.upgrade_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editProduct(provider),
        icon: const Icon(Icons.add),
        label: const Text('New Product'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                12,
                horizontalPadding,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    onChanged: provider.search,
                    decoration: InputDecoration(
                      hintText: 'Search products or designs',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: provider.searchText.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'ရှင်းလင်းရန်',
                              onPressed: () => provider.search(''),
                              icon: const Icon(Icons.close),
                            ),
                      filled: true,
                      fillColor: colors.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 42,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: provider.categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final category = provider.categories[index];
                        return ChoiceChip(
                          label: Text(category),
                          selected: provider.selectedCategory == category,
                          onSelected: (_) => provider.selectCategory(category),
                        );
                      },
                    ),
                  ),
                  if (provider.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Material(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.error_outline,
                          color: colors.onErrorContainer,
                        ),
                        title: Text(
                          'Product များကို ရယူရာတွင် အမှားရှိပါသည်',
                          style: TextStyle(color: colors.onErrorContainer),
                        ),
                        subtitle: Text(
                          provider.errorMessage!,
                          style: TextStyle(color: colors.onErrorContainer),
                        ),
                        trailing: IconButton(
                          tooltip: 'ပြန်လည်ကြိုးစားရန်',
                          onPressed: uid == null
                              ? null
                              : () => provider.start(uid),
                          icon: const Icon(Icons.refresh),
                        ),
                      ),
                    ),
                  ],
                  if (provider.isMutating) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: 8),
                  Expanded(
                    child: provider.isLoading && provider.products.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : provider.filteredProducts.isEmpty
                        ? _emptyState(provider, colors)
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 88, top: 4),
                            itemCount: provider.filteredProducts.length,
                            itemBuilder: (context, index) => _productTile(
                              context,
                              provider,
                              uid ?? '',
                              provider.filteredProducts[index],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(ProductProvider provider, ColorScheme colors) {
    final hasFilter =
        provider.searchText.isNotEmpty || provider.selectedCategory != 'All';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasFilter ? Icons.search_off : Icons.inventory_2_outlined,
            size: 56,
            color: colors.outline,
          ),
          const SizedBox(height: 12),
          Text(
            hasFilter ? 'ကိုက်ညီသော Product မရှိပါ' : 'Product မရှိသေးပါ',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (!hasFilter) ...[
            const SizedBox(height: 4),
            Text(
              'New Product ကိုနှိပ်ပြီး စတင်ထည့်နိုင်ပါသည်။',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}
