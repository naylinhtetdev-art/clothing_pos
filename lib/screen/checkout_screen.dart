import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/cart_item.dart';
import '../providers/cart_provider.dart';
import '../services/sale_service.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    this.items,
    this.subtotal,
    this.discount = 0,
  });

  final List<CartItem>? items;
  final double? subtotal;
  final double discount;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  bool _isSubmitting = false;

  Future<void> _checkout() async {
    final cart = context.read<CartProvider>();
    final user = FirebaseAuth.instance.currentUser;
    final items = List<CartItem>.of(widget.items ?? cart.items);
    if (_isSubmitting || items.isEmpty || user == null) return;

    setState(() => _isSubmitting = true);
    try {
      await SaleService().recordSale(
        uid: user.uid,
        saleId: cart.checkoutId,
        items: items,
      );
      if (!mounted) return;
      cart.clearCart();
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Sale completed')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Checkout failed: $error')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final items = widget.items ?? cart.items;
    final subtotal =
        widget.subtotal ??
        items.fold<double>(0, (sum, item) => sum + item.total);
    final total = subtotal - widget.discount;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: items.isEmpty
          ? const Center(child: Text('Cart is empty'))
          : Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.product.itemName),
                        subtitle: Text(
                          '${item.size.size} · ${item.variant.color} '
                          '(${item.variant.codeNumber})\n'
                          '${item.quantity} x '
                          '${item.unitPrice.toStringAsFixed(0)} MMK',
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _summaryRow(
                          'Subtotal',
                          '${subtotal.toStringAsFixed(0)} MMK',
                        ),
                        const SizedBox(height: 6),
                        _summaryRow(
                          'Discount',
                          '${widget.discount.toStringAsFixed(0)} MMK',
                        ),
                        const Divider(height: 18),
                        _summaryRow(
                          'TOTAL',
                          '${total.toStringAsFixed(0)} MMK',
                          emphasized: true,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _checkout,
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text('PAY ${total.toStringAsFixed(0)} MMK'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
