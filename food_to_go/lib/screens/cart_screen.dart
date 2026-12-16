
import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';
import '../services/cart_service.dart';
import '../services/app_data.dart';
import '../widgets/food_image.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({
    super.key,
    required this.appData,
    this.notice,
  });

  final AppData appData;
  final String? notice;

  void _checkout(BuildContext context) {
    if (appData.cart.items.isEmpty) return;

    final unavailable = appData.cart.items.any(
      (item) => !item.food.isAvailable,
    );

    if (unavailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Remove unavailable items before checking out.',
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          appData: appData,
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // ONLINE PAYMENT DEMO
  // ------------------------------------------------------------

  Future<void> _showOnlinePayment(
    BuildContext context,
  ) async {
    final selected = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;

        return Container(
          padding: const EdgeInsets.fromLTRB(
            22, 12, 22, 28,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Online Payment',
                style: Theme.of(sheetContext)
                    .textTheme
                    .headlineSmall,
              ),

              const SizedBox(height: 6),

              Text(
                'Choose your preferred payment method.',
                style: TextStyle(
                  color: colors.onSurface.withValues(
                    alpha: 0.65,
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // GCASH OPTION
              Material(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.pop(sheetContext, true);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 55,
                          height: 55,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0876D1),
                            borderRadius:
                                BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet,
                            color: Colors.white,
                            size: 29,
                          ),
                        ),

                        const SizedBox(width: 15),

                        const Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GCash',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Online wallet payment',
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Coming soon',
                                style: TextStyle(
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 17,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(sheetContext, false);
                  },
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (selected == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'GCash payment is still in development.',
            ),
          ),
        );
    }
  }

  // ------------------------------------------------------------
  // MAIN CART UI
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Cart'),
        centerTitle: false,
      ),

      body: AnimatedBuilder(
        animation: appData,
        builder: (context, _) {
          final cart = appData.cart;

          if (cart.items.isEmpty) {
            return const PageNotice(
              icon: Icons.shopping_bag_outlined,
              message: 'Your cart is empty.',
            );
          }

          return Column(
            children: [
              if (notice case final message?)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(message),
                ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      '${cart.totalItems} items in your cart',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium,
                    ),

                    const SizedBox(height: 16),

                    for (final item in cart.items)
                      Card(
                        margin: const EdgeInsets.only(
                          bottom: 14,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(14),
                                child: FoodImage(
                                  imageUrl: item.food.imageUrl,
                                  width: 92,
                                  height: 100,
                                ),
                              ),

                              const SizedBox(width: 14),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.food.name,
                                      style: const TextStyle(
                                        fontWeight:
                                            FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),

                                    const SizedBox(height: 5),

                                    Text(
                                      item.purchaseLabel,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),

                                    const SizedBox(height: 5),

                                    Text(
                                      '₱${item.unitPrice.toStringAsFixed(2)} each',
                                    ),

                                    const SizedBox(height: 8),

                                    Row(
                                      children: [
                                        Text(
                                          'Qty: ${item.quantity}',
                                          style: const TextStyle(
                                            fontWeight:
                                                FontWeight.w600,
                                          ),
                                        ),

                                        const Spacer(),

                                        Text(
                                          '₱${item.subtotal.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            color: colors.primary,
                                            fontWeight:
                                                FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),

                                    if (!item.food.isAvailable)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(
                                          top: 6,
                                        ),
                                        child: Text(
                                          'Currently unavailable',
                                          style: TextStyle(
                                            color: colors.error,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    const SizedBox(height: 10),

                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.edit_outlined,
                        ),
                        title: const Text('Manage your items'),
                        subtitle: const Text(
                          'Change quantities or remove food.',
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                        ),
                        onTap: () {
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  _CartQuantitiesScreen(
                                appData: appData,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // ------------------------------------------------
              // BOTTOM PAYMENT SUMMARY
              // ------------------------------------------------

              Container(
                padding: const EdgeInsets.fromLTRB(
                  20, 18, 20, 18,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  border: Border(
                    top: BorderSide(
                      color: colors.outlineVariant,
                    ),
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),

                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),

                          Text(
                            '₱${cart.totalPrice.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w900,
                              fontSize: 23,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // ONLINE PAYMENT BUTTON
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _showOnlinePayment(context),
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                          ),
                          label: const Text(
                            'Online Payment',
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(15),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // EXISTING CHECKOUT
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _checkout(context),
                          icon: const Icon(
                            Icons.shopping_bag_outlined,
                          ),
                          label: const Text(
                            'Proceed to Checkout',
                          ),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================
// EDIT CART QUANTITIES
// ============================================================

class _CartQuantitiesScreen extends StatelessWidget {
  const _CartQuantitiesScreen({
    required this.appData,
  });

  final AppData appData;

  @override
  Widget build(BuildContext context) {
    final cart = appData.cart;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Items'),
      ),

      body: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final items = cart.items;

          if (items.isEmpty) {
            return const Center(
              child: Text('Your cart is empty.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.food.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium,
                      ),

                      Text(item.purchaseLabel),

                      const SizedBox(height: 10),

                      Row(
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Decrease quantity',
                            onPressed: item.quantity <= 1
                                ? null
                                : () => cart.updateQuantity(
                                      index,
                                      item.quantity - 1,
                                    ),
                            icon: const Icon(
                              Icons.remove,
                            ),
                          ),

                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                            ),
                            child: Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          IconButton.filledTonal(
                            tooltip: 'Increase quantity',
                            onPressed: item.quantity >=
                                    CartService.maxItemQuantity
                                ? null
                                : () => cart.updateQuantity(
                                      index,
                                      item.quantity + 1,
                                    ),
                            icon: const Icon(
                              Icons.add,
                            ),
                          ),

                          const Spacer(),

                          IconButton(
                            tooltip: 'Remove item',
                            onPressed: () =>
                                cart.removeItem(index),
                            icon: const Icon(
                              Icons.delete_outline,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),

      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ),
    );
  }
}
