import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/cart_item.dart';
import '../providers/cart_provider.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Cart')),
      body: cart.items.isEmpty
          ? const Center(child: Text('Cart is empty'))
          : Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = cart.items[index];
                      return _cartItemCard(context, cart, item);
                    },
                  ),
                ),
                _cartSummary(context, cart),
              ],
            ),
    );
  }

  Widget _cartItemCard(BuildContext context, CartProvider cart, CartItem item) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 76, height: 88, child: _itemImage(item)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.product.itemName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.size.size} · ${item.variant.color}'
                              '${item.variant.codeNumber.isEmpty ? '' : ' · ${item.variant.codeNumber}'}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove item',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => cart.removeItem(item),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  Text(
                    '${item.unitPrice.toStringAsFixed(0)} MMK',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _quantityButton(
                        icon: Icons.remove,
                        tooltip: 'Decrease quantity',
                        onPressed: () => cart.decreaseQuantity(item),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '${item.quantity}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      _quantityButton(
                        icon: Icons.add,
                        tooltip: 'Increase quantity',
                        onPressed: () {
                          final increased = cart.increaseQuantity(item);
                          if (increased) return;
                          final message = item.variant.stockQuantity <= 0
                              ? 'Out of stock'
                              : 'Only ${(item.variant.stockQuantity - item.quantity).clamp(0, item.variant.stockQuantity)} '
                                    'left in stock.';
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(message)));
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemImage(CartItem item) {
    Widget placeholder() => Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.shopping_bag_outlined, size: 34),
    );

    final imagePath = item.variant.imageUrl;
    if (imagePath.isEmpty) return placeholder();
    final imageFile = File(imagePath);
    if (!imageFile.existsSync()) return placeholder();
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        imageFile,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => placeholder(),
      ),
    );
  }

  Widget _quantityButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton.outlined(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
      ),
    );
  }

  Widget _cartSummary(BuildContext context, CartProvider cart) {
    final subtotal = cart.total;
    const discount = 0.0;
    final total = subtotal - discount;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
        ),
        child: Column(
          children: [
            _summaryRow('Items', '${cart.totalQuantity}'),
            const SizedBox(height: 8),
            _summaryRow('Subtotal', '${subtotal.toStringAsFixed(0)} MMK'),
            const SizedBox(height: 8),
            _summaryRow('Discount', '${discount.toStringAsFixed(0)} MMK'),
            const Divider(height: 20),
            _summaryRow(
              'TOTAL',
              '${total.toStringAsFixed(0)} MMK',
              emphasized: true,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CheckoutScreen(
                        items: List.of(cart.items),
                        subtotal: subtotal,
                        discount: discount,
                      ),
                    ),
                  );
                },
                child: const Text('CHECKOUT'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool emphasized = false}) {
    final style = TextStyle(
      fontWeight: emphasized ? FontWeight.bold : FontWeight.normal,
      fontSize: emphasized ? 17 : 14,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}
