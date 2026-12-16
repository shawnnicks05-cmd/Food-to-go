
import 'package:material_ui/material_ui.dart';

import '../models/food_item.dart';
import '../models/food_stall.dart';
import '../models/pickup_order.dart';
import '../services/app_data.dart';
import '../widgets/food_image.dart';
import '../widgets/role_scaffold.dart';

import 'product_detail_screen.dart';
import 'stall_menu_screen.dart';
import 'favorites_screens.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'reports_concerns_screen.dart';
import 'notifications_screen.dart';
import 'cart_screen.dart';

class CustomerHomeRedesign extends StatefulWidget {
  const CustomerHomeRedesign({
    super.key,
    required this.email,
    required this.appData,
    required this.profileMetadata,
    required this.onSignOut,
    required this.onOpenCart,
  });

  final String email;
  final AppData appData;
  final Map<String, dynamic> profileMetadata;
  final VoidCallback onSignOut;
  final VoidCallback onOpenCart;

  @override
  State<CustomerHomeRedesign> createState() =>
      _CustomerHomeRedesignState();
}

class _CustomerHomeRedesignState
    extends State<CustomerHomeRedesign> {
  final TextEditingController _searchController =
      TextEditingController();

  String _selectedCategory = 'All';
  String _search = '';

  AppData get appData => widget.appData;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openFavorites() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FavoritesScreen(appData: appData),
      ),
    );
  }

  void _openOrders() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrdersScreen(appData: appData),
      ),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          email: widget.email,
          onSignOut: widget.onSignOut,
          appData: appData,
          profileMetadata: widget.profileMetadata,
        ),
      ),
    );
  }

  void _openReports() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportsConcernsScreen(
          appData: appData,
        ),
      ),
    );
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          email: widget.email,
          profileMetadata: widget.profileMetadata,
          appData: appData,
          onOpenSettings: _openSettings,
        ),
      ),
    );
  }

  void _openStall(FoodStall stall) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StallMenuScreen(
          stallId: stall.id,
          appData: appData,
        ),
      ),
    );
  }

  void _openFood(FoodItem food, FoodStall stall) {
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
  }

  void _showAllStalls() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _AllStallsPage(
          appData: appData,
          onOpenStall: _openStall,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: appData,
      builder: (context, _) {
        final menu = [
          for (final stall in appData.stalls)
            if (stall.acceptsOrders)
              for (final food in stall.menu)
                (food: food, stall: stall),
        ];

        final categories = <String>{
          'All',
          ...menu.map((item) => item.food.category),
        }.toList();

        final filtered = menu.where((item) {
          final categoryMatch =
              _selectedCategory == 'All' ||
              item.food.category == _selectedCategory;

          final query = _search.toLowerCase();

          final searchMatch =
              query.isEmpty ||
              item.food.name.toLowerCase().contains(query) ||
              item.stall.name.toLowerCase().contains(query);

          return categoryMatch &&
              searchMatch &&
              item.food.isAvailable;
        }).toList();

        filtered.sort(
          (a, b) => b.food.orderCount.compareTo(
            a.food.orderCount,
          ),
        );

        final bestSellers = filtered.take(6).toList();

        final avatar = Uri.tryParse(
          widget.profileMetadata['avatar_url']?.toString() ?? '',
        );

        final photo = avatar != null &&
                ['http', 'https'].contains(avatar.scheme)
            ? NetworkImage(avatar.toString())
            : null;

        return RoleScaffold(
          appBar: AppBar(
            title: const Text('Food to Go'),
            actions: [
              IconButton(
                tooltip: 'Favorites',
                onPressed: _openFavorites,
                icon: const Icon(Icons.favorite_border),
              ),
              NotificationButton(
                appData: appData,
              ),
              ListenableBuilder(
                listenable: appData.cart,
                builder: (context, _) {
                  return IconButton(
                    tooltip: 'Cart',
                    onPressed: widget.onOpenCart,
                    icon: Badge(
                      isLabelVisible:
                          appData.cart.totalItems > 0,
                      label: Text(
                        '${appData.cart.totalItems}',
                      ),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                      ),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GestureDetector(
                  onTap: _openProfile,
                  child: CircleAvatar(
                    radius: 17,
                    foregroundImage: photo,
                    onForegroundImageError:
                        photo == null ? null : (_, _) {},
                    child: Text(
                      widget.email.isEmpty
                          ? '?'
                          : widget.email[0].toUpperCase(),
                    ),
                  ),
                ),
              ),
            ],
          ),

          navigation: (context, close) {
            return SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  const SizedBox(height: 14),
                  const CircleAvatar(
                    radius: 28,
                    child: Icon(
                      Icons.restaurant_menu,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Food to Go',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge,
                  ),
                  Text(
                    widget.email,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall,
                  ),
                  const Divider(height: 32),

                  _navigationItem(
                    context,
                    close,
                    Icons.home_outlined,
                    'Home',
                    () {},
                  ),

                  _navigationItem(
                    context,
                    close,
                    Icons.storefront_outlined,
                    'Browse Stalls',
                    _showAllStalls,
                  ),

                  _navigationItem(
                    context,
                    close,
                    Icons.favorite_border,
                    'Favorites',
                    _openFavorites,
                  ),

                  _navigationItem(
                    context,
                    close,
                    Icons.receipt_long_outlined,
                    'My Orders',
                    _openOrders,
                  ),

                  NotificationButton(
                    appData: appData,
                    inDrawer: true,
                    closeNavigation: close,
                  ),

                  _navigationItem(
                    context,
                    close,
                    Icons.support_agent,
                    'Reports & Concerns',
                    _openReports,
                  ),

                  _navigationItem(
                    context,
                    close,
                    Icons.settings_outlined,
                    'Settings',
                    _openSettings,
                  ),

                  const Divider(height: 30),

                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Log out'),
                    onTap: () {
                      close();
                      widget.onSignOut();
                    },
                  ),
                ],
              ),
            );
          },

          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 1150,
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  18, 12, 18, 30,
                ),
                children: [
                  // GREETING
                  Text(
                    'Good food, good mood.',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall,
                  ),

                  const SizedBox(height: 5),

                  Text(
                    'What are you craving today?',
                    style: TextStyle(
                      color: colors.onSurface.withValues(
                        alpha: 0.65,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // SEARCH BAR
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() => _search = value);
                    },
                    decoration: InputDecoration(
                      hintText: 'Search food or foodstall...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                              icon: const Icon(Icons.close),
                            )
                          : const Icon(Icons.tune),
                    ),
                  ),

                  const SizedBox(height: 22),

                  // HERO BANNER
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          colors.primaryContainer,
                          colors.surfaceContainer,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your next favorite meal\nis just a few taps away.',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      color: colors
                                          .onPrimaryContainer,
                                      height: 1.3,
                                    ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Browse the campus foodstalls.',
                                style: TextStyle(
                                  color: colors
                                      .onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: _showAllStalls,
                                icon: const Icon(
                                  Icons.restaurant,
                                ),
                                label: const Text('Explore food'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.lunch_dining,
                          size: 65,
                          color: colors.primary,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // CATEGORY FILTER
                  _sectionHeader(
                    context,
                    'Explore Categories',
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        final selected =
                            _selectedCategory == category;

                        return ChoiceChip(
                          label: Text(category),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              _selectedCategory = category;
                            });
                          },
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 28),

                  // FOOD SECTION
                  Row(
                    children: [
                      Expanded(
                        child: _sectionHeader(
                          context,
                          _search.isEmpty
                              ? 'Recommended for you'
                              : 'Search Results',
                        ),
                      ),
                      TextButton(
                        onPressed: _showAllStalls,
                        child: const Text('View all'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  if (bestSellers.isEmpty)
                    _emptyMessage(context),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns =
                          constraints.maxWidth >= 850
                              ? 3
                              : constraints.maxWidth >= 540
                                  ? 2
                                  : 1;

                      final width =
                          (constraints.maxWidth -
                              (columns - 1) * 14) /
                          columns;

                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (final item in bestSellers)
                            SizedBox(
                              width: width,
                              child: _FoodRecommendationCard(
                                food: item.food,
                                stall: item.stall,
                                appData: appData,
                                onTap: () => _openFood(
                                  item.food,
                                  item.stall,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 30),

                  // FOODSTALL SECTION
                  Row(
                    children: [
                      Expanded(
                        child: _sectionHeader(
                          context,
                          'Available Foodstalls',
                        ),
                      ),
                      TextButton(
                        onPressed: _showAllStalls,
                        child: const Text('See all'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    height: 174,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: appData.stalls
                          .where((s) => s.acceptsOrders)
                          .length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final stalls = appData.stalls
                            .where((s) => s.acceptsOrders)
                            .toList();

                        final stall = stalls[index];

                        return SizedBox(
                          width: 175,
                          child: Card(
                            child: InkWell(
                              onTap: () => _openStall(stall),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(14),
                                        child: FoodImage(
                                          imageUrl: stall.imageUrl,
                                          width: double.infinity,
                                          placeholderIcon:
                                              Icons.storefront,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      stall.name,
                                      maxLines: 1,
                                      overflow:
                                          TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${stall.pickupMinutes} min pickup',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 28),

                  // FAVORITES
                  Row(
                    children: [
                      Expanded(
                        child: _sectionHeader(
                          context,
                          'Your Favorites',
                        ),
                      ),
                      TextButton(
                        onPressed: _openFavorites,
                        child: const Text('See all'),
                      ),
                    ],
                  ),

                  if (appData.favorites.isEmpty)
                    _emptyMessage(
                      context,
                      message:
                          'Save your favorite meals to find them here.',
                      icon: Icons.favorite_border,
                    )
                  else
                    ...appData.favorites.take(3).map((food) {
                      final stall = appData.stalls
                          .where(
                            (s) => s.menu.any(
                              (item) => item.id == food.id,
                            ),
                          )
                          .firstOrNull;

                      if (stall == null) {
                        return const SizedBox.shrink();
                      }

                      return Card(
                        child: ListTile(
                          contentPadding:
                              const EdgeInsets.all(10),
                          leading: FoodImage(
                            imageUrl: food.imageUrl,
                            width: 55,
                            height: 55,
                          ),
                          title: Text(food.name),
                          subtitle: Text(
                            '${stall.name} · ₱${food.lowestPrice.toStringAsFixed(2)}',
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                          ),
                          onTap: () => _openFood(food, stall),
                        ),
                      );
                    }),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _navigationItem(
    BuildContext context,
    VoidCallback close,
    IconData icon,
    String title,
    VoidCallback action,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: () {
        close();
        action();
      },
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    String title,
  ) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleLarge
          ?.copyWith(fontWeight: FontWeight.w800),
    );
  }

  Widget _emptyMessage(
    BuildContext context, {
    String message = 'No food items available right now.',
    IconData icon = Icons.restaurant_outlined,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            Icon(icon, size: 30),
            const SizedBox(width: 14),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// FOOD RECOMMENDATION CARD
// WITH FADE + SLIDE ENTRANCE ANIMATION
// ============================================================

class _FoodRecommendationCard extends StatelessWidget {
  const _FoodRecommendationCard({
    required this.food,
    required this.stall,
    required this.appData,
    required this.onTap,
  });

  final FoodItem food;
  final FoodStall stall;
  final AppData appData;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // ANIMATION: Fade in + slight upward movement
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: 0.0,
        end: 1.0,
      ),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(
              0,
              12 * (1 - value),
            ),
            child: child,
          ),
        );
      },

      // ORIGINAL FOOD CARD
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  FoodImage(
                    imageUrl: food.imageUrl,
                    width: double.infinity,
                    height: 155,
                  ),

                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: colors.surface.withValues(
                        alpha: 0.9,
                      ),
                      shape: const CircleBorder(),
                      child: ListenableBuilder(
                        listenable: appData,
                        builder: (context, _) {
                          final favorite =
                              appData.isFavorite(food.id);

                          return IconButton(
                            tooltip: favorite
                                ? 'Remove favorite'
                                : 'Add favorite',
                            onPressed: () async {
                              try {
                                await appData.toggleFavorite(
                                  food.id,
                                );
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not update favorite.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            icon: Icon(
                              favorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: favorite
                                  ? colors.primary
                                  : colors.onSurface,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium,
                    ),

                    const SizedBox(height: 4),

                    Text(
                      stall.name,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall,
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'From ₱${food.lowestPrice.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),

                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 19,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ALL FOODSTALLS
// ============================================================

class _AllStallsPage extends StatelessWidget {
  const _AllStallsPage({
    required this.appData,
    required this.onOpenStall,
  });

  final AppData appData;
  final void Function(FoodStall) onOpenStall;

  @override
  Widget build(BuildContext context) {
    final stalls = appData.stalls
        .where((stall) => stall.acceptsOrders)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Browse Foodstalls'),
      ),

      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final stall in stalls)
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),

                leading: FoodImage(
                  imageUrl: stall.imageUrl,
                  width: 75,
                  height: 75,
                ),

                title: Text(
                  stall.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                subtitle: Text(
                  '${stall.menu.length} menu items · ${stall.pickupMinutes} min pickup',
                ),

                trailing: const Icon(
                  Icons.chevron_right,
                ),

                onTap: () => onOpenStall(stall),
              ),
            ),

          if (stalls.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: Text(
                  'No foodstalls are accepting orders right now.',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
