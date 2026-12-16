import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'widgets/canteen_ui.dart';
import 'widgets/role_scaffold.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_type.dart';
import 'models/food_stall.dart';
import 'screens/product_detail_screen.dart';
import 'models/food_item.dart';
import 'models/pickup_order.dart';
import 'services/app_data.dart';
import 'screens/cart_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/favorites_screens.dart';
import 'screens/owner_menu_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stall_menu_screen.dart';
import 'screens/stall_sales_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/reports_concerns_screen.dart';
import 'widgets/food_image.dart';
import 'screens/customer_home_redesign.dart';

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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unable to log out: $error')));
      }
    }
  }

  void _openCart(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CartScreen(appData: appData)),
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
        (accountType == AccountType.foodStall && storefrontId == null)) {
      return _PendingApprovalScreen(
        email: email,
        onRefreshApproval: onRefreshApproval,
        requestedName: profileMetadata['requested_stall_name'] as String?,
        onSaveStallName: onRefreshApproval == null
            ? null
            : appData.updateRequestedStallName,
        loadDeclineReason: onRefreshApproval == null
            ? null
            : appData.loadStorefrontDeclineReason,
        onSignOut: () => _signOut(context),
      );
    }

    if (appData.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (appData.loadError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to load your data from Supabase.'),
                const SizedBox(height: 8),
                Text(appData.loadError!, textAlign: TextAlign.center),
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

      if (stall == null || !appData.canManageStorefront(stall.id)) {
        return _PendingApprovalScreen(
          email: email,
          onRefreshApproval: onRefreshApproval,
          requestedName: profileMetadata['requested_stall_name'] as String?,
          onSaveStallName: onRefreshApproval == null
              ? null
              : appData.updateRequestedStallName,
          loadDeclineReason: onRefreshApproval == null
              ? null
              : appData.loadStorefrontDeclineReason,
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

    return CustomerHomeRedesign(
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
            .where(
              (item) =>
                  item.food.isAvailable &&
                  item.stall.acceptsOrders &&
                  item.food.orderCount > 0,
            )
            .toList()
          ..sort((a, b) {
            final byOrders = b.food.orderCount.compareTo(a.food.orderCount);
            return byOrders != 0
                ? byOrders
                : a.food.name.compareTo(b.food.name);
          });
    final favorites = menu.where((item) => appData.isFavorite(item.food.id));

    final avatar = Uri.tryParse(
      profileMetadata['avatar_url']?.toString() ?? '',
    );
    final photo = avatar != null && ['http', 'https'].contains(avatar.scheme)
        ? NetworkImage(avatar.toString())
        : null;
    return RoleScaffold(
      appBar: AppBar(
        title: const Text('Food to Go'),
        actions: [
          IconButton(
            tooltip: 'Favorites',
            onPressed: () => _openFavorites(context),
            icon: const Icon(Icons.favorite_border),
          ),
          ListenableBuilder(
            listenable: appData.cart,
            builder: (context, _) => IconButton(
              tooltip: 'Cart',
              onPressed: onOpenCart,
              icon: Badge(
                isLabelVisible: appData.cart.totalItems > 0,
                label: Text('${appData.cart.totalItems}'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(
                  email: email,
                  profileMetadata: profileMetadata,
                  appData: appData,
                  onOpenSettings: () => _openSettings(context),
                ),
              ),
            ),
            icon: CircleAvatar(
              radius: 14,
              foregroundImage: photo,
              onForegroundImageError: photo == null ? null : (_, _) {},
              child: Text(
                email.isEmpty ? '?' : email.characters.first.toUpperCase(),
              ),
            ),
          ),
        ],
      ),
      navigation: (context, close) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(8),
          children: [
            ListTile(title: const Text('Food to Go'), subtitle: Text(email)),
            const Divider(),
            ListTile(
              selected: true,
              leading: const Icon(Icons.home_outlined),
              title: const Text('Home'),
              onTap: close,
            ),
            for (final (icon, label, open) in [
              (Icons.storefront_outlined, 'See all stalls', _openAllStalls),
              (Icons.receipt_long_outlined, 'My Orders', _openOrders),
            ])
              _drawerLink(context, close, icon, label, open),
            NotificationButton(
              appData: appData,
              inDrawer: true,
              closeNavigation: close,
            ),
            _drawerLink(
              context,
              close,
              Icons.support_agent,
              'Reports & Concerns',
              _openReportsConcerns,
            ),
            _drawerLink(
              context,
              close,
              Icons.settings_outlined,
              'Settings',
              _openSettings,
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: () {
                close();
                onSignOut();
              },
            ),
          ],
        ),
      ),
      body: _DashboardOrders(
        appData: appData,
        builder: (context, orders, _) {
          final active =
              orders.where((order) => order.status == 'ready').firstOrNull ??
              orders.firstOrNull;
          final stalls =
              appData.stalls.where((stall) => stall.acceptsOrders).toList()
                ..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );
          final savedStalls = appData.favoriteStalls;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (active?.status == 'ready') _activeOrder(context, active!),
                  _browseCard(context),
                  if (active != null && active.status != 'ready')
                    _activeOrder(context, active),
                  if (appData.preferencesFailed)
                    ListTile(
                      title: const Text('Could not load some favorites.'),
                      trailing: TextButton(
                        onPressed: appData.retryPreferences,
                        child: const Text('Try again'),
                      ),
                    ),
                  const SizedBox(height: 24),
                  _sectionTitle(context, 'Available Stalls'),
                  if (stalls.isEmpty)
                    _emptyCard(
                      context,
                      Icons.storefront_outlined,
                      'No stalls are accepting orders.',
                    ),
                  LayoutBuilder(
                    builder: (context, constraints) => Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final stall in stalls.take(4))
                          SizedBox(
                            width: (constraints.maxWidth - 12) / 2,
                            child: Card(
                              margin: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _openStallMenu(context, stall),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      FoodImage(
                                        imageUrl: stall.imageUrl,
                                        height: 84,
                                        placeholderIcon:
                                            Icons.storefront_outlined,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        stall.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '~${stall.pickupMinutes} min',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => _openAllStalls(context),
                      child: const Text('View all stalls'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionTitle(context, 'Best Sellers'),
                  if (bestSellers.isEmpty)
                    _emptyCard(
                      context,
                      Icons.local_fire_department_outlined,
                      'No best sellers yet.',
                    ),
                  for (final item in bestSellers.take(3))
                    _foodLink(context, item.food, item.stall),
                  const SizedBox(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: _sectionTitle(context, 'Favorites'),
                    trailing: TextButton(
                      onPressed: () => _openFavorites(context),
                      child: const Text('See all'),
                    ),
                  ),
                  if (favorites.isEmpty && savedStalls.isEmpty)
                    _emptyCard(
                      context,
                      Icons.favorite_border,
                      'No favorites yet.',
                    ),
                  if (favorites.isNotEmpty) const Text('Food'),
                  for (final item in favorites.take(3))
                    _foodLink(context, item.food, item.stall),
                  if (savedStalls.isNotEmpty) const Text('Stalls'),
                  for (final stall in savedStalls.take(3))
                    Card(
                      child: ListTile(
                        leading: FoodImage(
                          imageUrl: stall.imageUrl,
                          width: 48,
                          height: 48,
                        ),
                        title: Text(stall.name),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openStallMenu(context, stall),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openStallMenu(BuildContext context, FoodStall stall) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => StallMenuScreen(stallId: stall.id, appData: appData),
      ),
    );
  }

  Widget _activeOrder(BuildContext context, PickupOrder order) => Card(
    child: ListTile(
      leading: Icon(
        order.status == 'ready'
            ? Icons.takeout_dining_outlined
            : Icons.receipt_long_outlined,
      ),
      title: Text(order.statusLabel),
      subtitle: Text('${order.stallName} · #${order.code}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => OrdersScreen(appData: appData, focusOrder: order),
        ),
      ),
    ),
  );

  Widget _browseCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primaryContainer, colors.surfaceContainerLow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Canteen pickup',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Signed in as $email',
              style: TextStyle(color: colors.onPrimaryContainer),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _openAllStalls(context),
              icon: const Icon(Icons.search),
              label: const Text('Browse menu'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard(BuildContext context, IconData icon, String message) =>
      Card(
        margin: EdgeInsets.zero,
        child: ListTile(leading: Icon(icon), title: Text(message)),
      );

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  Widget _drawerLink(
    BuildContext context,
    VoidCallback close,
    IconData icon,
    String title,
    void Function(BuildContext) open,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    onTap: () {
      close();
      open(context);
    },
  );

  Widget _foodLink(
    BuildContext context,
    FoodItem food,
    FoodStall stall,
  ) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      leading: FoodImage(imageUrl: food.imageUrl, width: 52, height: 52),
      title: Text(food.name),
      subtitle: Text('${stall.name} · ₱${food.lowestPrice.toStringAsFixed(2)}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ProductDetailScreen(food: food, stall: stall, appData: appData),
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
            Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          DropdownMenuItem(
                            value: stall.id,
                            child: Text(stall.name),
                          ),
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
                      onChanged: (value) =>
                          setState(() => _availableOnly = value),
                    ),
                  ],
                ),
              ),
            ),
            if (filtering) ...[
              if (results.isEmpty) const Text('No food matches these filters.'),
              for (final item in results)
                Card(
                  child: ListTile(
                    leading: FoodImage(
                      imageUrl: item.food.imageUrl,
                      width: 48,
                      height: 48,
                    ),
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

  Future<void> _toggleStallLike(BuildContext context) async {
    try {
      await appData.toggleStallLike(stall.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to update your storefront like: $error'),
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
            FoodImage(imageUrl: stall.imageUrl, height: 155),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                        Text('${stall.menu.length} menu items'),
                      ],
                    ),
                  ),

                  Column(
                    children: [
                      IconButton(
                        tooltip: appData.hasLiked(stall.id)
                            ? 'Remove saved stall'
                            : 'Save stall',
                        onPressed: appData.isUpdatingLike(stall.id)
                            ? null
                            : () => _toggleStallLike(context),
                        icon: Icon(
                          appData.hasLiked(stall.id)
                              ? Icons.thumb_up
                              : Icons.favorite_border,
                        ),
                      ),
                      Text('${appData.likesFor(stall.id)}'),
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

class _DashboardOrders extends StatefulWidget {
  const _DashboardOrders({
    super.key,
    required this.appData,
    this.stallId,
    required this.builder,
  });

  final AppData appData;
  final String? stallId;
  final Widget Function(BuildContext, List<PickupOrder>, String?) builder;

  @override
  State<_DashboardOrders> createState() => _DashboardOrdersState();
}

class _DashboardOrdersState extends State<_DashboardOrders> {
  List<PickupOrder> _orders = [];
  Timer? _timer;
  VoidCallback? _stopWatching;
  bool _loading = false;
  bool _refreshAgain = false;
  bool _live = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final stallId = widget.stallId;
    if (stallId != null) {
      _stopWatching = widget.appData.watchStallOrders(
        stallId,
        onChange: _refresh,
        onConnection: (connected) {
          if (!mounted) return;
          setState(() => _live = connected);
          if (connected) _refresh();
        },
      );
    }
    _refresh();
    _timer = Timer.periodic(Duration(seconds: stallId == null ? 15 : 5), (
      timer,
    ) {
      if (!_loading &&
          (!_live || timer.tick % 6 == 0) &&
          ModalRoute.isCurrentOf(context) == true) {
        _refresh();
      }
    });
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    if (_loading) {
      _refreshAgain = true;
      return;
    }
    _loading = true;
    try {
      final orders = await widget.appData.loadActiveOrders(
        stallId: widget.stallId,
      );
      if (mounted) {
        setState(() {
          _orders = orders;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _loading = false;
      if (_refreshAgain && mounted) {
        _refreshAgain = false;
        unawaited(_refresh());
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    final stop = _stopWatching;
    if (stop != null) {
      // Ignore close callbacks after the widget has been disposed.
      scheduleMicrotask(stop);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _orders,
    _failed || (_stopWatching != null && !_live) ? 'Reconnecting…' : null,
  );
}

class _OwnerDashboard extends StatefulWidget {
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

  @override
  State<_OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<_OwnerDashboard> {
  bool _savingPause = false;
  final _orderCounts = GlobalKey<_DashboardOrdersState>();
  late Future<Map<String, dynamic>> _sales = widget.appData.loadDailySales(
    widget.stall.id,
  );

  Future<void> _openOrders({String? status}) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => OrdersScreen(
          appData: widget.appData,
          stallId: widget.stall.id,
          initialStatus: status,
        ),
      ),
    );
    if (mounted) {
      unawaited(_orderCounts.currentState?._refresh());
      setState(() {
        _sales = widget.appData.loadDailySales(widget.stall.id);
      });
    }
  }

  Future<void> _toggleOrders() async {
    setState(() => _savingPause = true);
    try {
      await widget.appData.setStallPaused(
        widget.stall,
        !widget.stall.ordersPaused,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update stall availability. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingPause = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stall = widget.stall;
    final theme = Theme.of(context);
    return RoleScaffold(
      appBar: AppBar(
        title: const Text('Food Stall Dashboard'),
        actions: [
          IconButton(
            tooltip: 'My profile',
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(
                  email: widget.email,
                  profileMetadata: widget.profileMetadata,
                  appData: widget.appData,
                  stall: stall,
                ),
              ),
            ),
            icon: const Icon(Icons.person_outline),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      navigation: (context, close) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(8),
          children: [
            ListTile(
              title: Text(stall.name),
              subtitle: const Text('Stall staff'),
            ),
            const Divider(),
            ListTile(
              selected: true,
              leading: const Icon(Icons.dashboard_outlined),
              title: const Text('Dashboard'),
              onTap: close,
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Stall Orders'),
              onTap: () {
                close();
                _openOrders();
              },
            ),
            for (final (icon, title, page) in [
              (
                Icons.edit_note,
                'Manage Menu',
                OwnerMenuScreen(stallId: stall.id, appData: widget.appData),
              ),
              (
                Icons.bar_chart,
                'Daily sales',
                StallSalesScreen(stall: stall, appData: widget.appData),
              ),
              (
                Icons.settings_outlined,
                'Settings',
                SettingsScreen(
                  email: widget.email,
                  onSignOut: widget.onSignOut,
                  profileMetadata: widget.profileMetadata,
                  appData: widget.appData,
                  stall: stall,
                ),
              ),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(title),
                onTap: () {
                  close();
                  Navigator.of(
                    context,
                  ).push<void>(MaterialPageRoute(builder: (_) => page));
                },
              ),
            const Divider(),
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
      ),
      body: _DashboardOrders(
        key: _orderCounts,
        appData: widget.appData,
        stallId: stall.id,
        builder: (context, orders, connection) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Welcome, ${stall.name}',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(widget.email),
                const SizedBox(height: 12),
                FoodImage(imageUrl: stall.imageUrl, height: 145),
                const SizedBox(height: 8),
                StatusLabel(
                  stall.ordersPaused
                      ? 'Orders paused'
                      : stall.acceptsOrders
                      ? 'Open for orders · About ${stall.pickupMinutes} min'
                      : 'Closed for orders',
                  attention: !stall.acceptsOrders,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text('Orders', style: theme.textTheme.titleLarge),
                    ),
                    IconButton(
                      tooltip: 'Refresh order counts',
                      onPressed: () => _orderCounts.currentState?._refresh(),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (connection != null) Text(connection),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final (status, label) in [
                      ('placed', 'New'),
                      ('preparing', 'Preparing'),
                      ('ready', 'Ready'),
                    ])
                      ActionChip(
                        label: Text(
                          '$label · ${orders.where((order) => order.status == status).length}',
                        ),
                        onPressed: () => _openOrders(status: status),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _openOrders(),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Stall Orders'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OwnerMenuScreen(
                            stallId: stall.id,
                            appData: widget.appData,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Manage Menu'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _savingPause ? null : _toggleOrders,
                      icon: Icon(
                        stall.ordersPaused ? Icons.play_arrow : Icons.pause,
                      ),
                      label: Text(
                        stall.ordersPaused ? 'Resume orders' : 'Pause orders',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Today’s summary', style: theme.textTheme.titleLarge),
                FutureBuilder<Map<String, dynamic>>(
                  future: _sales,
                  builder: (context, snapshot) {
                    final sales = snapshot.data;
                    final items = sales?['items'] as List? ?? [];
                    return Card(
                      child: ListTile(
                        title: Text(
                          sales == null
                              ? 'Daily sales'
                              : '${sales['orders']} completed pickups',
                        ),
                        subtitle: sales == null
                            ? null
                            : Text(
                                '₱${(sales['total'] as num).toStringAsFixed(2)} in sales'
                                '${items.isEmpty ? '' : ' · Top item: ${items.first['food_name']}'}',
                              ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StallSalesScreen(
                              stall: stall,
                              appData: widget.appData,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                const Text(
                  'You can only manage the storefront assigned to your account.',
                ),
              ],
            ),
          ),
        ),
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
    this.requestedName,
    this.onSaveStallName,
    this.loadDeclineReason,
    this.message =
        'Your Food Stall account is waiting for administrator approval and storefront assignment.',
  });

  final String email;
  final String message;
  final Future<void> Function()? onRefreshApproval;
  final VoidCallback onSignOut;
  final String? requestedName;
  final Future<void> Function(String)? onSaveStallName;
  final Future<String?> Function()? loadDeclineReason;

  @override
  State<_PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<_PendingApprovalScreen> {
  bool _refreshing = false;
  String? _refreshMessage;

  late final _stallName = TextEditingController(text: widget.requestedName);
  bool _savingName = false;
  String? _declineReason;

  @override
  void initState() {
    super.initState();
    _loadDecision();
  }

  Future<void> _loadDecision() async {
    try {
      final reason = await widget.loadDeclineReason?.call();
      if (mounted) setState(() => _declineReason = reason);
    } catch (error) {
      if (mounted) {
        setState(
          () => _refreshMessage =
              'Unable to load request status. Try Check approval.',
        );
      }
    }
  }

  @override
  void dispose() {
    _stallName.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _stallName.text.trim();
    if (_savingName || name.isEmpty) return;
    setState(() => _savingName = true);
    try {
      await widget.onSaveStallName!(name);
      if (mounted) {
        setState(() {
          _declineReason = null;
          _refreshMessage = 'Stall request submitted for review.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _refreshMessage = error is StateError
              ? error.message
              : 'Could not save your stall name. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _refreshing = true;
      _refreshMessage = null;
    });

    try {
      await widget.onRefreshApproval!();
      if (mounted) await _loadDecision();

      if (mounted) {
        setState(() {
          _refreshMessage ??= _declineReason == null
              ? 'Still awaiting approval.'
              : null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _refreshMessage = 'Could not check approval. Try again.';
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final busy = _savingName || _refreshing;
    final declined = _declineReason != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stall application'),
        actions: [
          IconButton(
            tooltip: 'Log out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              color: colors.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CircleAvatar(
                        backgroundColor: declined
                            ? colors.errorContainer
                            : colors.primaryContainer,
                        foregroundColor: declined
                            ? colors.onErrorContainer
                            : colors.onPrimaryContainer,
                        child: Icon(
                          declined
                              ? Icons.info_outline
                              : Icons.hourglass_top_rounded,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      declined ? 'Request declined' : 'Account Pending',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(_declineReason ?? widget.message),
                    const SizedBox(height: 8),
                    Text(widget.email, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 20),
                    if (widget.onSaveStallName != null) ...[
                      TextField(
                        controller: _stallName,
                        enabled: !busy,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Stall name',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      FilledButton(
                        onPressed: busy || _stallName.text.trim().isEmpty
                            ? null
                            : _saveName,
                        child: Text(
                          _savingName
                              ? 'Saving…'
                              : declined
                              ? 'Resubmit request'
                              : 'Save stall name',
                        ),
                      ),
                    ],
                    if (widget.onRefreshApproval != null)
                      OutlinedButton.icon(
                        onPressed: busy ? null : _refresh,
                        icon: const Icon(Icons.refresh),
                        label: Text(
                          _refreshing ? 'Checking approval…' : 'Check approval',
                        ),
                      ),
                    if (_refreshMessage case final message?) ...[
                      const SizedBox(height: 8),
                      Semantics(liveRegion: true, child: Text(message)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
