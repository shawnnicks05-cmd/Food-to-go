
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_type.dart';
import 'models/food_stall.dart';
import 'screens/product_detail_screen.dart';
import 'models/food_item.dart';
import 'services/app_data.dart';
import 'screens/cart_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/favorites_screens.dart';
import 'screens/owner_menu_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stall_menu_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/reports_concerns_screen.dart';
import 'widgets/food_image.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.email,
    required this.accountType,
    required this.storefrontId,
    required this.appData,
    this.profileMetadata = const {},
    this.onRefreshApproval,
  });

  final String email;
  final AccountType accountType;
  final String? storefrontId;
  final Future<void> Function()? onRefreshApproval;
  final AppData appData;
  final Map<String, dynamic> profileMetadata;

  Future<void> _signOut(BuildContext context) async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to log out: $error')),
        );
      }
    }
  }

  void _openCart(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CartScreen(appData: appData),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appData,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (accountType == AccountType.pending ||
        (accountType == AccountType.foodStall &&
            storefrontId == null)) {
      return _PendingApprovalScreen(
        email: email,
        onRefreshApproval: onRefreshApproval,
        onSignOut: () => _signOut(context),
      );
    }

    if (appData.isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (appData.loadError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Unable to load your data from Supabase.',
                ),
                const SizedBox(height: 8),
                Text(
                  appData.loadError!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: appData.retryLoad,
                  child: const Text('Try again'),
                ),
                TextButton.icon(
                  onPressed: () => _signOut(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (accountType == AccountType.foodStall) {
      final stall = appData.getStall(storefrontId!);

      if (stall == null ||
          !appData.canManageStorefront(stall.id)) {
        return _PendingApprovalScreen(
          email: email,
          onRefreshApproval: onRefreshApproval,
          message:
              'Ask the administrator to verify that your storefront is assigned only to your account.',
          onSignOut: () => _signOut(context),
        );
      }

      return _OwnerDashboard(
        email: email,
        stall: stall,
        appData: appData,
        profileMetadata: profileMetadata,
        onSignOut: () => _signOut(context),
      );
    }

    if (accountType == AccountType.admin) {
      return AdminDashboardScreen(
        appData: appData,
        onSignOut: () => _signOut(context),
      );
    }

    return _CustomerHome(
      email: email,
      appData: appData,
      profileMetadata: profileMetadata,
      onSignOut: () => _signOut(context),
      onOpenCart: () => _openCart(context),
    );
  }
}

// ============================================================
// REGULAR USER HOME
// ============================================================

class _CustomerHome extends StatelessWidget {
  const _CustomerHome({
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

  void _openAllStalls(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _AllStallsScreen(appData: appData),
      ),
    );
  }

  // Open Favorites
  void _openFavorites(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FavoritesScreen(appData: appData)),
    );
  }

  // Open Settings
  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          email: email,
          onSignOut: onSignOut,
          appData: appData,
          profileMetadata: profileMetadata,
        ),
      ),
    );
  }

  // Open Reports and Concerns
  void _openReportsConcerns(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportsConcernsScreen(appData: appData),
      ),
    );
  }

  // Open My Orders
  void _openOrders(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OrdersScreen(appData: appData)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final menu = [
      for (final stall in appData.stalls)
        for (final food in stall.menu) (food: food, stall: stall),
    ];
    final bestSellers =
        menu
            .where((item) => item.food.isAvailable && item.food.orderCount > 0)
            .toList()
          ..sort((a, b) {
            final byOrders = b.food.orderCount.compareTo(a.food.orderCount);
            return byOrders != 0
                ? byOrders
                : a.food.name.compareTo(b.food.name);
          });
    final favorites = menu.where((item) => appData.isFavorite(item.food.id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Food to Go'),
        actions: [
          NotificationButton(appData: appData),
          IconButton(
            tooltip: 'Cart',
            onPressed: onOpenCart,
            icon: Badge(
              isLabelVisible: appData.cart.totalItems > 0,
              label: Text('${appData.cart.totalItems}'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Favorites',
            onPressed: () => _openFavorites(context),
            icon: const Icon(Icons.favorite_border),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                tileColor: Theme.of(context).colorScheme.primaryContainer,
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: const Text('Food to Go'),
                subtitle: Text(email),
              ),
              const Divider(),
              _drawerLink(
                context,
                Icons.storefront_outlined,
                'See all stalls',
                _openAllStalls,
              ),
              _drawerLink(
                context,
                Icons.receipt_long_outlined,
                'My Orders',
                _openOrders,
              ),
              _drawerLink(
                context,
                Icons.support_agent,
                'Reports & Concerns',
                _openReportsConcerns,
              ),
              _drawerLink(
                context,
                Icons.settings_outlined,
                'Settings',
                _openSettings,
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text('Signed in as $email'),
          const SizedBox(height: 16),
          _sectionTitle(context, 'Best Sellers'),
          if (bestSellers.isEmpty) const Text('No best sellers yet.'),
          for (final item in bestSellers.take(3))
            _foodLink(context, item.food, item.stall),
          const SizedBox(height: 20),
          _sectionTitle(context, 'Favorites'),
          if (favorites.isEmpty) const Text('No favorites yet.'),
          for (final item in favorites.take(3))
            _foodLink(context, item.food, item.stall),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );

  Widget _drawerLink(
    BuildContext context,
    IconData icon,
    String title,
    void Function(BuildContext) open,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    onTap: () {
      Navigator.pop(context);
      open(context);
    },
  );

  Widget _foodLink(BuildContext context, FoodItem food, FoodStall stall) =>
      Card(
        child: ListTile(
          title: Text(food.name),
          subtitle: Text(stall.name),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetailScreen(
                food: food,
                stall: stall,
                appData: appData,
              ),
            ),
          ),
        ),
      );
}

class _AllStallsScreen extends StatefulWidget {
  const _AllStallsScreen({required this.appData});

  final AppData appData;

  @override
  State<_AllStallsScreen> createState() => _AllStallsScreenState();
}

class _AllStallsScreenState extends State<_AllStallsScreen> {
  String _query = '';
  String? _stallId;
  String? _category;
  bool _availableOnly = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('See all stalls')),
    body: AnimatedBuilder(
      animation: widget.appData,
      builder: (context, _) {
        final stalls = widget.appData.stalls;
        final categories = {
          for (final stall in stalls)
            for (final food in stall.menu) food.category,
        }.toList()..sort();
        final stallId = stalls.any((stall) => stall.id == _stallId)
            ? _stallId
            : null;
        final category = categories.contains(_category) ? _category : null;
        final filtering =
            _query.isNotEmpty ||
            stallId != null ||
            category != null ||
            _availableOnly;
        final results = [
          for (final stall in stalls)
            if (stallId == null || stall.id == stallId)
              for (final food in stall.menu)
                if ((category == null || category == food.category) &&
                    (!_availableOnly ||
                        (food.isAvailable && stall.acceptsOrders)) &&
                    (food.name.toLowerCase().contains(_query) ||
                        stall.name.toLowerCase().contains(_query) ||
                        food.category.toLowerCase().contains(_query)))
                  (food: food, stall: stall),
        ];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search food or stalls',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(stallId),
              initialValue: stallId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Stall'),
              hint: const Text('All stalls'),
              items: [
                const DropdownMenuItem(child: Text('All stalls')),
                for (final stall in stalls)
                  DropdownMenuItem(value: stall.id, child: Text(stall.name)),
              ],
              onChanged: (value) => setState(() => _stallId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey((category, 'category')),
              initialValue: category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              hint: const Text('All categories'),
              items: [
                const DropdownMenuItem(child: Text('All categories')),
                for (final name in categories)
                  DropdownMenuItem(value: name, child: Text(name)),
              ],
              onChanged: (value) => setState(() => _category = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available now'),
              value: _availableOnly,
              onChanged: (value) => setState(() => _availableOnly = value),
            ),
            if (filtering) ...[
              if (results.isEmpty) const Text('No food matches these filters.'),
              for (final item in results)
                Card(
                  child: ListTile(
                    title: Text(item.food.name),
                    subtitle: Text(
                      '${item.stall.name} · ${item.food.category}',
                    ),
                    trailing:
                        (item.food.isAvailable && item.stall.acceptsOrders)
                        ? const Icon(Icons.chevron_right)
                        : const Text('Unavailable'),
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(
                          food: item.food,
                          stall: item.stall,
                          appData: widget.appData,
                        ),
                      ),
                    ),
                  ),
                ),
            ] else ...[
              if (stalls.isEmpty) const Text('No stalls available.'),
              for (final stall in stalls)
                _StallCard(
                  stall: stall,
                  appData: widget.appData,
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StallMenuScreen(
                        stallId: stall.id,
                        appData: widget.appData,
                      ),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
}

// ============================================================
// FOOD STALL CARD
// ============================================================

class _StallCard extends StatelessWidget {
  const _StallCard({
    required this.stall,
    required this.appData,
    required this.onTap,
  });

  final FoodStall stall;
  final AppData appData;
  final VoidCallback onTap;

  Future<void> _toggleStallLike(
    BuildContext context,
  ) async {
    try {
      await appData.toggleStallLike(stall.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to update your storefront like: $error',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FoodImage(
              imageUrl: stall.imageUrl,
              height: 155,
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          stall.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(stall.description),
                        const SizedBox(height: 5),
                        Text(
                          '${stall.menu.length} menu items',
                        ),
                      ],
                    ),
                  ),

                  Column(
                    children: [
                      IconButton(
                        tooltip: appData.hasLiked(stall.id)
                            ? 'Unlike storefront'
                            : 'Like storefront',
                        onPressed:
                            appData.isUpdatingLike(stall.id)
                                ? null
                                : () =>
                                    _toggleStallLike(context),
                        icon: Icon(
                          appData.hasLiked(stall.id)
                              ? Icons.thumb_up
                              : Icons.thumb_up_alt_outlined,
                        ),
                      ),
                      Text(
                        '${appData.likesFor(stall.id)}',
                      ),
                    ],
                  ),

                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// FOOD STALL OWNER DASHBOARD
// ============================================================

class _OwnerDashboard extends StatelessWidget {
  const _OwnerDashboard({
    required this.email,
    required this.stall,
    required this.appData,
    required this.profileMetadata,
    required this.onSignOut,
  });

  final String email;
  final FoodStall stall;
  final AppData appData;
  final Map<String, dynamic> profileMetadata;
  final VoidCallback onSignOut;

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          email: email,
          profileMetadata: profileMetadata,
          appData: appData,
          stall: stall,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Food Stall Dashboard'),
        actions: [
          IconButton(
            tooltip: 'My profile',
            onPressed: () => _openProfile(context),
            icon: const Icon(Icons.person_outline),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Welcome back',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 6),

          Text(email),

          const SizedBox(height: 22),

          FoodImage(
            imageUrl: stall.imageUrl,
            height: 170,
          ),

          const SizedBox(height: 16),

          Text(
            stall.name,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          Text(stall.description),

          const SizedBox(height: 18),

          Card(
            child: ListTile(
              leading: MediaQuery.sizeOf(context).width < 400
                  ? null
                  : const Icon(Icons.restaurant_menu),
              title: const Text('Menu items'),
              subtitle: Text(
                '${stall.menu.length} items',
              ),
            ),
          ),

          Card(
            child: ListTile(
              leading: const Icon(
                Icons.thumb_up_alt_outlined,
              ),
              title: const Text('Storefront likes'),
              subtitle: Text(
                '${appData.likesFor(stall.id)} likes',
              ),
            ),
          ),

          const SizedBox(height: 18),

          FilledButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OwnerMenuScreen(
                    stallId: stall.id,
                    appData: appData,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.edit_note),
            label: const Text('Manage Menu'),
          ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OrdersScreen(
                  appData: appData,
                  stallId: stall.id,
                ),
              ),
            ),
            icon: const Icon(
              Icons.receipt_long_outlined,
            ),
            label: const Text('Stall Orders'),
          ),

          const SizedBox(height: 10),

          const Text(
            'You can only manage the storefront assigned to your account.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PENDING APPROVAL SCREEN
// ============================================================

class _PendingApprovalScreen extends StatefulWidget {
  const _PendingApprovalScreen({
    required this.email,
    required this.onSignOut,
    this.onRefreshApproval,
    this.message =
        'Your Food Stall account is waiting for administrator approval and storefront assignment.',
  });

  final String email;
  final String message;
  final Future<void> Function()? onRefreshApproval;
  final VoidCallback onSignOut;

  @override
  State<_PendingApprovalScreen> createState() =>
      _PendingApprovalScreenState();
}

class _PendingApprovalScreenState
    extends State<_PendingApprovalScreen> {
  bool _refreshing = false;
  String? _refreshMessage;

  Future<void> _refresh() async {
    setState(() {
      _refreshing = true;
      _refreshMessage = null;
    });

    try {
      await widget.onRefreshApproval!();

      if (mounted) {
        setState(() {
          _refreshMessage = 'Still awaiting approval.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _refreshMessage =
              'Unable to check approval: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _refreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Food to Go'),
        actions: [
          IconButton(
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.hourglass_top_rounded,
                size: 65,
              ),

              const SizedBox(height: 18),

              Text(
                'Account Pending',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),

              const SizedBox(height: 10),

              Text(
                widget.message,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              Text(
                widget.email,
                style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 20),

              if (widget.onRefreshApproval != null)
                FilledButton.icon(
                  onPressed: _refreshing ? null : _refresh,
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    _refreshing
                        ? 'Checking approval…'
                        : 'Check approval',
                  ),
                ),

              if (_refreshMessage != null)
                Text(
                  _refreshMessage!,
                  textAlign: TextAlign.center,
                ),

              OutlinedButton.icon(
                onPressed: widget.onSignOut,
                icon: const Icon(Icons.logout),
                label: const Text('Log Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
