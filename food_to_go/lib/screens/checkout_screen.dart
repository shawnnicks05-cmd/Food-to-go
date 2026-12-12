import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_data.dart';
import 'orders_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.appData});

  final AppData appData;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String _paymentMethod = 'Cash on Pickup';
  bool _placingOrder = false;
  String? _error;

  Future<void> _placeOrder() async {
    if (_placingOrder || widget.appData.cart.items.isEmpty) return;

    setState(() {
      _placingOrder = true;
      _error = null;
    });
    final items = widget.appData.cart.items;
    final paymentMethod = _paymentMethod;

    try {
      final order = await widget.appData.placeOrder(
        items: items,
        paymentMethod: paymentMethod,
      );
      if (!mounted) return;
      widget.appData.cart.clearCart();

      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => _OrderConfirmationScreen(
            order: order,
            appData: widget.appData,
            paymentMethod: paymentMethod,
          ),
        ),
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.code) {
          'PGRST202' =>
            'Checkout needs Supabase upgrade 08. Ask an admin to apply it, then try again. Your items are still in the cart.',
          'P0001' => error.message,
          _ => 'Could not place your order. Try again.',
        };
      });
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not place your order. Try again.');
    } finally {
      if (mounted) setState(() => _placingOrder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = widget.appData.cart;

    return PopScope(
      canPop: !_placingOrder,
      child: Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Order Summary',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...cart.items.map(
              (item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.food.name),
                subtitle: Text('${item.purchaseLabel} × ${item.quantity}'),
                trailing: Text('₱${item.subtotal.toStringAsFixed(2)}'),
              ),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Total',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: Text(
                '₱${cart.totalPrice.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Payment Method',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            RadioGroup<String>(
              groupValue: _paymentMethod,
              onChanged: (value) {
                if (value != null) setState(() => _paymentMethod = value);
              },
              child: Column(
                children: [
                  RadioListTile<String>(
                    enabled: !_placingOrder,
                    value: 'Cash on Pickup',
                    title: const Text('Cash on Pickup'),
                  ),
                  RadioListTile<String>(
                    enabled: !_placingOrder,
                    value: 'Pay at Stall',
                    title: const Text('Pay at Stall'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_error != null) ...[
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _placingOrder ? null : _placeOrder,
              child: _placingOrder
                  ? const CircularProgressIndicator()
                  : const Text('Place Order'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Pay when you pick up your order.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderConfirmationScreen extends StatefulWidget {
  const _OrderConfirmationScreen({
    required this.order,
    required this.appData,
    required this.paymentMethod,
  });

  final PlacedOrder order;
  final AppData appData;
  final String paymentMethod;

  @override
  State<_OrderConfirmationScreen> createState() =>
      _OrderConfirmationScreenState();
}

class _OrderConfirmationScreenState extends State<_OrderConfirmationScreen> {
  Timer? _returnTimer;

  @override
  void initState() {
    super.initState();
    _returnTimer = Timer(const Duration(seconds: 7), () {
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  void dispose() {
    _returnTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order Confirmation')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 76,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 18),
              Text(
                'Order placed!',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Show this ticket at pickup. Returning home in 7 seconds.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Order #${widget.order.code}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
              Text('Items: ${widget.order.itemCount}'),
              Text('Payment: ${widget.paymentMethod}'),
              Text('Total: ₱${widget.order.total.toStringAsFixed(2)}'),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () {
                  _returnTimer?.cancel();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrdersScreen(appData: widget.appData),
                    ),
                  );
                },
                child: const Text('Track order'),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                  child: const Text('Back to Home'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
