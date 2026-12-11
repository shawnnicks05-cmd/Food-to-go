import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';

import '../models/food_item.dart';
import '../models/food_stall.dart';
import '../services/app_data.dart';
import '../widgets/food_image.dart';
import 'product_detail_screen.dart';
import 'stall_menu_screen.dart';

class FavoritesScreen extends StatelessWidget {
  final AppData appData;

  const FavoritesScreen({super.key, required this.appData});

  FoodStall? _findStall(FoodItem food) {
    for (final stall in appData.stalls) {
      if (stall.menu.any((item) => item.id == food.id)) {
        return stall;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appData,
      builder: (context, child) {
        final favorites = appData.favorites;

        final foodList = favorites.isEmpty
            ? const PageNotice(
                icon: Icons.favorite_border,
                message: 'No favorites yet',
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: favorites.length,
                itemBuilder: (context, index) {
                  final food = favorites[index];
                  final stall = _findStall(food);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(10),
                      leading: FoodImage(
                        imageUrl: food.imageUrl,
                        width: 75,
                        height: 75,
                      ),
                      title: Text(
                        food.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'From ₱${food.lowestPrice.toStringAsFixed(2)}',
                      ),
                      onTap: stall == null
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ProductDetailScreen(
                                    food: food,
                                    stall: stall,
                                    appData: appData,
                                  ),
                                ),
                              );
                            },
                      trailing: IconButton(
                        tooltip: 'Remove from favorites',
                        icon: Icon(
                          Icons.favorite,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        onPressed: () async {
                          try {
                            await appData.toggleFavorite(food.id);
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Unable to update favorite: $error',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ),
                  );
                },
              );
        final stalls = appData.favoriteStalls;
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('My Favorites'),
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Food'),
                  Tab(text: 'Stalls'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                foodList,
                if (stalls.isEmpty)
                  const PageNotice(
                    icon: Icons.storefront_outlined,
                    message: 'No saved stalls yet.',
                  )
                else
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final stall in stalls)
                        Card(
                          child: ListTile(
                            leading: FoodImage(
                              imageUrl: stall.imageUrl,
                              width: 48,
                              height: 48,
                            ),
                            title: Text(stall.name),
                            subtitle: Text(
                              stall.acceptsOrders
                                  ? 'Open for orders'
                                  : 'Closed for orders',
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove saved stall',
                              icon: const Icon(Icons.favorite),
                              onPressed: appData.isUpdatingLike(stall.id)
                                  ? null
                                  : () async {
                                      try {
                                        await appData.toggleStallLike(stall.id);
                                      } catch (_) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Could not update this stall. Try again.',
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    },
                            ),
                            onTap: () => Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => StallMenuScreen(
                                  stallId: stall.id,
                                  appData: appData,
                                ),
                              ),
                            ),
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
  }
}
