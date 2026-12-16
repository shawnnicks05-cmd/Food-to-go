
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
      if (mounted) {
        setState(() {
          _error = 'Could not place your order. Try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _placingOrder = false);
      }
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
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            ...cart.items.map(
              (item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.food.name),
                subtitle: Text(
                  '${item.purchaseLabel} × ${item.quantity}',
                ),
                trailing: Text(
                  '₱${item.subtotal.toStringAsFixed(2)}',
                ),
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
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            RadioGroup<String>(
              groupValue: _paymentMethod,
              onChanged: (value) {
                if (value != null) {
                  setState(() => _paymentMethod = value);
                }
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
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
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

class _OrderConfirmationScreenState
    extends State<_OrderConfirmationScreen> {
  Timer? _returnTimer;
  int _secondsRemaining = 7;

  @override
  void initState() {
    super.initState();

    _returnTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (_secondsRemaining <= 1) {
          timer.cancel();
          Navigator.of(context).popUntil((route) => route.isFirst);
          return;
        }

        setState(() => _secondsRemaining--);
      },
    );
  }

  @override
  void dispose() {
    _returnTimer?.cancel();
    super.dispose();
  }

  void _goHome() {
    _returnTimer?.cancel();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _trackOrder() {
    _returnTimer?.cancel();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrdersScreen(appData: widget.appData),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Confirmation'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 22,
              vertical: 20,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 43,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Order successfully placed!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your food is one step closer.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 26),

                  // RECEIPT TICKET
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: colors.outlineVariant,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colors.shadow.withValues(alpha: 0.07),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 22,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(17),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.receipt_long_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'FOOD TO GO',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'PICKUP TICKET',
                                style: TextStyle(
                                  color: Colors.white70,
                                  letterSpacing: 2,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '#${widget.order.code}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              _ReceiptRow(
                                label: 'Order status',
                                value: 'Order placed',
                                valueColor: colors.primary,
                              ),
                              const SizedBox(height: 16),
                              _ReceiptRow(
                                label: 'Total items',
                                value: '${widget.order.itemCount}',
                              ),
                              const SizedBox(height: 16),
                              _ReceiptRow(
                                label: 'Payment method',
                                value: widget.paymentMethod,
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 20),
                                child: _DashedDivider(),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'TOTAL',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  Text(
                                    '₱${widget.order.total.toStringAsFixed(2)}',
                                    style: theme.textTheme.titleLarge
                                        ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerHighest
                                      .withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                      child: Text(
                                        'Keep this ticket number ready. Present it to the food stall when collecting your order.',
                                        style: TextStyle(height: 1.4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          child: _DashedDivider(),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 17,
                          ),
                          child: Text(
                            'THANK YOU FOR ORDERING!',
                            style: theme.textTheme.labelMedium?.copyWith(
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.bold,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // COMPACT, CENTERED ACTION BUTTONS
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _trackOrder,
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('Track order'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _goHome,
                        icon: const Icon(Icons.home_outlined),
                        label: const Text('Back to Home'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Returning home in $_secondsRemaining seconds',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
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
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedDividerPainter(
        color: Theme.of(context).colorScheme.outlineVariant,
      ),
      child: const SizedBox(
        width: double.infinity,
        height: 1,
      ),
    );
  }
}

class _DashedDividerPainter extends CustomPainter {
  const _DashedDividerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;

    const dashWidth = 6.0;
    const dashSpace = 4.0;

    var startX = 0.0;

    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset((startX + dashWidth).clamp(0, size.width), 0),
        paint,
      );

      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedDividerPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
