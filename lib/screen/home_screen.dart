import 'dart:io';

import 'package:clothing_pos/model/product_model.dart';
import 'package:clothing_pos/model/user_model.dart';
import 'package:clothing_pos/providers/cart_provider.dart';
import 'package:clothing_pos/providers/product_provider.dart';
import 'package:clothing_pos/screen/product_list_screen.dart';
import 'package:clothing_pos/screen/sale_history_screen.dart';
import 'package:clothing_pos/services/sale_service.dart';
import 'package:clothing_pos/widgets/cart_widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../model/product_variant_model.dart';
import '../model/size_model.dart';
import 'login_screen.dart';

class _HomeProductVariant {
  const _HomeProductVariant({required this.product, this.size, this.variant});

  final ProductModel product;
  final SizeModel? size;
  final ProductVariantModel? variant;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _PosHomeScreenState();
}

class _PosHomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final ProfileService _profileService = ProfileService();
  final TextEditingController _searchController = TextEditingController();

  UserModel? _profile;
  String _selectedSummaryFilter = 'Today';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        context.read<ProductProvider>().start(user.uid);
      }
    });
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _authService.currentUser;
    if (user == null) return;

    try {
      final snapshot = await _profileService.getProfile(user.uid);
      if (!context.mounted) return;
      final data = snapshot.data();
      final profile = data == null
          ? null
          : UserModel.fromProfile(
              uid: user.uid,
              email: user.email ?? '',
              data: data,
            );
      setState(() {
        _profile = profile;
      });
    } catch (e) {
      debugPrint('Profile error: $e');
      if (!context.mounted) return;
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    //final cartProvider = context.watch<CartProvider>();

    return Scaffold(
      backgroundColor: Colors.grey.shade200,
      appBar: AppBar(
        title: Text(
          _profile?.shopName ?? 'POS Home',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: const [CartIconButtonWidget()],
        //actions: [_buildCartIconButton(cartProvider)],
      ),
      drawer: _buildDrawer(context),
      // Bottom Bar ကို Selector သုံးပြီး Cart Quantity ပြောင်းမှပဲ Rebuild ဖြစ်အောင် လုပ်မည်
      bottomNavigationBar: Selector<CartProvider, int>(
        selector: (_, cart) => cart.totalQuantity,
        builder: (context, totalQuantity, child) {
          if (totalQuantity == 0) return const SizedBox.shrink();

          // Quantity > 0 မှသာ အောက်ခြေ ဘားတန်း ပေါ်မည်
          return const FloatingCheckoutBarWidget();
        },
      ),

      body: SafeArea(
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSummary(),
                      const SizedBox(height: 16),
                      _buildSearch(productProvider),
                      const SizedBox(height: 16),
                      _buildCategories(productProvider),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Products',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_visibleProductVariants(productProvider).length} Variants',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ];
          },
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildProductGrid(productProvider),
          ),
        ),
      ),
    );
  }

  // =========================
  // SUMMARY SECTION
  // =========================

  Widget _buildSummary() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: SaleService().salesStream(user.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildSummaryCardContainer(
            salesText: 'Loading...',
            ordersText: 'Loading...',
          );
        }

        if (snapshot.hasError) {
          return _buildSummaryCardContainer(
            salesText: '0 MMK',
            ordersText: '0',
          );
        }

        final docs = snapshot.data?.docs ?? [];
        final now = DateTime.now();

        final filteredDocs = docs.where((doc) {
          final data = doc.data();
          final timestamp = data['createdAt'] as Timestamp?;
          if (timestamp == null) return false;

          final date = timestamp.toDate();

          if (_selectedSummaryFilter == 'Today') {
            return date.year == now.year &&
                date.month == now.month &&
                date.day == now.day;
          } else if (_selectedSummaryFilter == 'Yesterday') {
            final yesterday = now.subtract(const Duration(days: 1));
            return date.year == yesterday.year &&
                date.month == yesterday.month &&
                date.day == yesterday.day;
          } else if (_selectedSummaryFilter == 'This Week') {
            final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
            final startOfDay = DateTime(
              startOfWeek.year,
              startOfWeek.month,
              startOfWeek.day,
            );
            return date.isAfter(startOfDay) ||
                date.isAtSameMomentAs(startOfDay);
          }
          return true;
        }).toList();

        double totalSales = 0;
        for (final doc in filteredDocs) {
          totalSales += (doc.data()['total'] ?? 0).toDouble();
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Sales Overview',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  DropdownButton<String>(
                    value: _selectedSummaryFilter,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'Today', child: Text('Today')),
                      DropdownMenuItem(
                        value: 'Yesterday',
                        child: Text('Yesterday'),
                      ),
                      DropdownMenuItem(
                        value: 'This Week',
                        child: Text('This Week'),
                      ),
                      DropdownMenuItem(
                        value: 'All Sales',
                        child: Text('All Sales'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedSummaryFilter = value;
                        });
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSummaryCardContainer(
                salesTitle: 'Sales ($_selectedSummaryFilter)',
                salesText: '${totalSales.toStringAsFixed(0)} MMK',
                ordersText: '${filteredDocs.length}',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryCardContainer({
    String salesTitle = 'Total Sales',
    required String salesText,
    required String ordersText,
  }) {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            title: salesTitle,
            value: salesText,
            icon: Icons.payments_outlined,
            color: Colors.blue.shade50,
            iconColor: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            title: 'Orders',
            value: ordersText,
            icon: Icons.receipt_long_outlined,
            color: Colors.orange.shade50,
            iconColor: Colors.orange,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // =========================
  // SEARCH
  // =========================

  Widget _buildSearch(ProductProvider provider) {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        provider.search(value);
      },
      decoration: InputDecoration(
        hintText: 'Search product...',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  // =========================
  // CATEGORIES
  // =========================

  Widget _buildCategories(ProductProvider provider) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: provider.productNames.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final productName = provider.productNames[index];
          final selected = provider.selectedProductName == productName;

          return ChoiceChip(
            label: Text(productName),
            selected: selected,
            selectedColor: Theme.of(context).primaryColor,
            labelStyle: TextStyle(
              color: selected ? Colors.white : Colors.black87,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
            onSelected: (_) {
              provider.selectProductName(productName);
            },
          );
        },
      ),
    );
  }

  // =========================
  // PRODUCT GRID
  // =========================

  Widget _buildProductGrid(ProductProvider provider) {
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final entries = _visibleProductVariants(provider);

    if (entries.isEmpty) {
      return const Center(
        child: Text('No products found', style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _productCard(provider, entries[index]);
      },
    );
  }

  List<_HomeProductVariant> _visibleProductVariants(ProductProvider provider) {
    final query = provider.searchText.trim().toLowerCase();
    final entries = <_HomeProductVariant>[];

    for (final product in provider.homeFilteredProducts) {
      final sizes = product.sizes;
      if (sizes.isEmpty) {
        entries.add(_HomeProductVariant(product: product));
        continue;
      }

      for (final size in sizes) {
        if (size.colorVariants.isEmpty) {
          entries.add(_HomeProductVariant(product: product, size: size));
          continue;
        }
        for (final variant in size.colorVariants) {
          final matchesProduct =
              product.itemName.toLowerCase().contains(query) ||
              product.category.toLowerCase().contains(query);
          final matchesVariant =
              size.size.toLowerCase().contains(query) ||
              variant.color.toLowerCase().contains(query) ||
              variant.codeNumber.toLowerCase().contains(query);
          if (query.isEmpty || matchesProduct || matchesVariant) {
            entries.add(
              _HomeProductVariant(
                product: product,
                size: size,
                variant: variant,
              ),
            );
          }
        }
      }
    }
    return entries;
  }

  void _addVariantToCart(_HomeProductVariant entry) {
    final product = entry.product;
    final size = entry.size;
    final variant = entry.variant;
    if (size == null || variant == null) return;

    final cart = context.read<CartProvider>();
    if (variant.stockQuantity <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Out of stock')));
      return;
    }

    final quantityInCart = cart.quantityForVariant(
      productId: product.id,
      sizeId: size.id,
      variantId: variant.id,
    );
    final added = cart.addVariant(
      product: product,
      size: size,
      variant: variant,
    );
    if (!added) {
      final remaining = (variant.stockQuantity - quantityInCart).clamp(
        0,
        variant.stockQuantity,
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Only $remaining left in stock.')));
    }
  }

  // =========================
  // PRODUCT CARD
  // =========================

  Widget _productCard(ProductProvider provider, _HomeProductVariant entry) {
    final product = entry.product;
    final size = entry.size;
    final variant = entry.variant;
    final stock = variant?.stockQuantity ?? 0;
    final inStock = stock > 0;
    final price = size?.price ?? product.price;

    return Card(
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              height: 112,
              child: _variantImage(provider, product, size, variant),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.itemName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Size: ${size?.size.isNotEmpty == true ? size!.size : '—'}',
                  ),
                  Text(
                    'Color: ${variant?.color.isNotEmpty == true ? variant!.color : '—'}'
                    '${variant?.codeNumber.isNotEmpty == true ? ' · ${variant!.codeNumber}' : ''}',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${price.toStringAsFixed(0)} MMK',
                    style: const TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    inStock ? 'In Stock · $stock' : 'Out of Stock · 0',
                    style: TextStyle(
                      color: inStock ? Colors.green.shade700 : Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: inStock
                          ? () => _addVariantToCart(entry)
                          : null,
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: const Text('Add'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _variantImage(
    ProductProvider provider,
    ProductModel product,
    SizeModel? size,
    ProductVariantModel? variant,
  ) {
    Widget placeholder() => Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.shopping_bag_outlined,
        size: 40,
        color: Colors.blue.shade700,
      ),
    );

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || size == null || variant == null) return placeholder();

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FutureBuilder<File?>(
        future: provider.getVariantImageFile(
          uid: uid,
          productId: product.id,
          designId: 'general',
          sizeId: size.id,
          variantId: variant.id,
        ),
        builder: (context, snapshot) {
          final image = snapshot.data;
          if (image == null || !image.existsSync()) return placeholder();
          return Image.file(
            image,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => placeholder(),
          );
        },
      ),
    );
  }

  // =========================
  // DRAWER WIDGET
  // =========================

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      width: MediaQuery.of(context).size.width * 0.8,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 50, 16, 16),
                  color: Colors.white,
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 30,
                        child: Icon(Icons.store, size: 32),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _profile?.shopName ?? 'Shop Name',
                              style: const TextStyle(
                                color: Colors.blue,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _profile?.email ?? '',
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Trial Version',
                                style: TextStyle(
                                  color: Colors.amber,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.location_on_outlined,
                    color: Colors.black87,
                  ),
                  title: Text(
                    _profile?.shopAddress.isNotEmpty == true
                        ? _profile!.shopAddress
                        : 'No Address Set',
                    style: const TextStyle(color: Colors.black87),
                  ),
                  onTap: () {},
                ),
                ListTile(
                  leading: const Icon(
                    Icons.inventory_2_outlined,
                    color: Colors.black87,
                  ),
                  title: const Text('Products Management'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProductListScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history, color: Colors.black87),
                  title: const Text('Sale History'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SaleHistoryScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.light_mode_outlined,
                    color: Colors.black87,
                  ),
                  title: const Text('Display Setting'),
                  onTap: () => Navigator.pop(context),
                ),
                ListTile(
                  leading: const Icon(Icons.language, color: Colors.black87),
                  title: const Text('Language'),
                  onTap: () => Navigator.pop(context),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.privacy_tip_outlined,
                    color: Colors.black87,
                  ),
                  title: const Text('Terms & Privacy'),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Logout Button
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: () async {
                Navigator.pop(context);
                final cart = context.read<CartProvider>();
                final productProvider = context.read<ProductProvider>();

                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Logout'),
                    content: const Text(
                      'Are you sure you want to logout? All local cache will be cleared.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context, true);
                        },
                        child: const Text(
                          'Logout',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await FirebaseAuth.instance.signOut();
                  cart.clearCart();
                  productProvider.clearProducts();

                  if (!context.mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout_rounded, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Logout',
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // App Version
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'POS for Android v1.0.0',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
