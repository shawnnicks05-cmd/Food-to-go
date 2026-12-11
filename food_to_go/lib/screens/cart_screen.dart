import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';
import '../services/cart_service.dart';

import '../services/app_data.dart';
import '../widgets/food_image.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key, required this.appData, this.notice});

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
          content: Text('Remove unavailable items before checking out.'),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CheckoutScreen(appData: appData)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('My Cart')),
      body: AnimatedBuilder(
        animation: appData,
        builder: (context, _) {
          final cart = appData.cart;

          if (cart.items.isEmpty) {
            return const PageNotice(
              icon: Icons.shopping_cart_outlined,
              message: 'Your cart is empty.',
            );
          }

          return Column(
            children: [
              if (notice case final message?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(message),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: cart.items.length,
                  itemBuilder: (context, index) {
                    final item = cart.items[index];

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: FoodImage(
                          imageUrl: item.food.imageUrl,
                          width: 56,
                          height: 56,
                        ),
                        title: Text(item.food.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${item.purchaseLabel} × ${item.quantity}'),
                            Text('₱${item.unitPrice.toStringAsFixed(2)} each'),
                            if (!item.food.isAvailable)
                              const Text('Currently unavailable'),
                            Text(
                              '₱${item.subtotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Total',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '₱${cart.totalPrice.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  _CartQuantitiesScreen(appData: appData),
                            ),
                          ),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit items'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => _checkout(context),
                          child: const Text('Proceed to Checkout'),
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

class _CartQuantitiesScreen extends StatelessWidget {
  const _CartQuantitiesScreen({required this.appData});

  final AppData appData;

  @override
  Widget build(BuildContext context) {
    final cart = appData.cart;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit items')),
      body: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final items = cart.items;
          if (items.isEmpty) {
            return const Center(child: Text('Your cart is empty.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.food.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(item.purchaseLabel),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Decrease quantity',
                            onPressed: item.quantity <= 1
                                ? null
                                : () => cart.updateQuantity(
                                    index,
                                    item.quantity - 1,
                                  ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text('${item.quantity}'),
                          IconButton(
                            tooltip: 'Increase quantity',
                            onPressed:
                                item.quantity >= CartService.maxItemQuantity
                                ? null
                                : () => cart.updateQuantity(
                                    index,
                                    item.quantity + 1,
                                  ),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          IconButton(
                            tooltip: 'Remove item',
                            onPressed: () => cart.removeItem(index),
                            icon: const Icon(Icons.delete_outline),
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
