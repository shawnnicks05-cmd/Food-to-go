
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'widgets/canteen_ui.dart';
import 'widgets/role_scaffold.dart';
import 'account_type.dart';
import 'models/food_stall.dart';
import 'models/pickup_order.dart';
import 'services/app_data.dart';
import 'screens/cart_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/owner_menu_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stall_sales_screen.dart';
import 'screens/settings_screen.dart';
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to log out: $error')),
        );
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
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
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
// DASHBOARD ORDER LOADER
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
  final Widget Function(
    BuildContext,
    List<PickupOrder>,
    String?,
  ) builder;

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

    _timer = Timer.periodic(
      Duration(seconds: stallId == null ? 15 : 5),
      (timer) {
        if (!_loading &&
            (!_live || timer.tick % 6 == 0) &&
            ModalRoute.isCurrentOf(context) == true) {
          _refresh();
        }
      },
    );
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
      if (mounted) {
        setState(() => _failed = true);
      }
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
      scheduleMicrotask(stop);
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      _orders,
      _failed || (_stopWatching != null && !_live)
          ? 'Reconnecting…'
          : null,
    );
  }
}

// ============================================================
// FOOD STALL OWNER DASHBOARD
// ============================================================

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

  late Future<Map<String, dynamic>> _sales =
      widget.appData.loadDailySales(widget.stall.id);

  String? _activePanel;

  String _orderFilter = 'all';
  String _orderSort = 'newest';

  void _togglePanel(String panel) {
    setState(() {
      _activePanel = _activePanel == panel ? null : panel;
    });
  }

  void _closePanel() {
    if (_activePanel != null) {
      setState(() => _activePanel = null);
    }
  }

  Future<void> _openOrders({
    String? status,
    PickupOrder? focusOrder,
  }) async {
    _closePanel();

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => OrdersScreen(
          appData: widget.appData,
          stallId: widget.stall.id,
          initialStatus: status,
          focusOrder: focusOrder,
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
            content: Text(
              'Could not update stall availability. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingPause = false);
      }
    }
  }

  List<PickupOrder> _ordersForStatus(
    List<PickupOrder> orders,
    String status,
  ) {
    final result = orders
        .where((order) => order.status == status)
        .toList();

    result.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return result;
  }

  List<PickupOrder> _sortOrders(List<PickupOrder> orders) {
    final result = List<PickupOrder>.from(orders);

    switch (_orderSort) {
      case 'oldest':
        result.sort(
          (a, b) => a.createdAt.compareTo(b.createdAt),
        );
        break;

      case 'ticket':
        result.sort((a, b) {
          final aTicket = a.ticketNumber;
          final bTicket = b.ticketNumber;

          if (aTicket == null && bTicket == null) return 0;
          if (aTicket == null) return 1;
          if (bTicket == null) return -1;

          return aTicket.compareTo(bTicket);
        });
        break;

      case 'newest':
      default:
        result.sort(
          (a, b) => b.createdAt.compareTo(a.createdAt),
        );
        break;
    }

    return result;
  }

  String _statusName(String status) {
    switch (status) {
      case 'placed':
        return 'New';
      case 'preparing':
        return 'Preparing';
      case 'ready':
        return 'Ready';
      default:
        return status;
    }
  }

  Color _statusColor(String status, BuildContext context) {
    switch (status) {
      case 'placed':
        return Colors.orange;
      case 'preparing':
        return Colors.blue;
      case 'ready':
        return Colors.green;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  Widget _orderPreviewSection(
    BuildContext context,
    List<PickupOrder> orders,
    String status,
  ) {
    final theme = Theme.of(context);
    final color = _statusColor(status, context);
    final latestOrders = _ordersForStatus(orders, status).take(3).toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    _statusName(status),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${orders.where((order) => order.status == status).length}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'View ${_statusName(status)} orders',
                  onPressed: () => _openOrders(status: status),
                  icon: const Icon(Icons.arrow_forward_ios, size: 16),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (latestOrders.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'No ${_statusName(status).toLowerCase()} orders.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final order in latestOrders)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 17,
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Text(
                    '#',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(
                  'Ticket #${order.code}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${order.items.length} item(s) · ${order.createdAt.toLocal().toString().substring(0, 16)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openOrders(
                  status: order.status,
                  focusOrder: order,
                ),
              ),
          if (latestOrders.isNotEmpty &&
              orders.where((order) => order.status == status).length > 3)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _openOrders(status: status),
                child: const Text('View all'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ordersPanel(
    BuildContext context,
    List<PickupOrder> orders,
  ) {
    final theme = Theme.of(context);

    final filtered = _orderFilter == 'all'
        ? orders
        : orders.where((order) => order.status == _orderFilter).toList();

    final sorted = _sortOrders(filtered);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Filter by status',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final (value, label) in [
                    ('all', 'All'),
                    ('placed', 'New'),
                    ('preparing', 'Preparing'),
                    ('ready', 'Ready'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _orderFilter == value,
                      onSelected: (_) {
                        setState(() => _orderFilter = value);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _orderSort,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Sort orders',
                  prefixIcon: Icon(Icons.sort),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'newest',
                    child: Text('Newest first'),
                  ),
                  DropdownMenuItem(
                    value: 'oldest',
                    child: Text('Oldest first'),
                  ),
                  DropdownMenuItem(
                    value: 'ticket',
                    child: Text('Ticket number'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _orderSort = value);
                  }
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: sorted.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 42,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No orders found.',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Orders matching this filter will appear here.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final order = sorted[index];
                    final color = _statusColor(order.status, context);

                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.12),
                          child: Icon(
                            Icons.receipt_long_outlined,
                            color: color,
                          ),
                        ),
                        title: Text(
                          'Ticket #${order.code}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${order.items.length} item(s)'),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _statusName(order.status),
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openOrders(
                          status: order.status,
                          focusOrder: order,
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _openOrders(
              status: _orderFilter == 'all' ? null : _orderFilter,
            ),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open full order management'),
          ),
        ),
      ],
    );
  }

  Widget _slidePanel(
    BuildContext context,
    List<PickupOrder> orders,
  ) {
    final isOpen = _activePanel != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final panelWidth = constraints.maxWidth < 460
            ? constraints.maxWidth * 0.90
            : 420.0;

        return Stack(
          children: [
            if (isOpen)
              Positioned.fill(
                child: GestureDetector(
                  onTap: _closePanel,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.42),
                  ),
                ),
              ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOutCubic,
              top: 0,
              bottom: 0,
              right: isOpen ? 0 : -panelWidth - 12,
              width: panelWidth,
              child: Material(
                elevation: 12,
                color: Theme.of(context).colorScheme.surface,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLow,
                        border: Border(
                          bottom: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _activePanel == 'orders'
                                  ? 'Stall Orders'
                                  : 'Manage Menu',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close panel',
                            onPressed: _closePanel,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _activePanel == 'orders'
                          ? _ordersPanel(context, orders)
                          : _activePanel == 'menu'
                              ? OwnerMenuScreen(
                                  stallId: widget.stall.id,
                                  appData: widget.appData,
                                )
                              : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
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
                _togglePanel('orders');
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Manage Menu'),
              onTap: () {
                close();
                _togglePanel('menu');
              },
            ),
            ListTile(
              leading: const Icon(Icons.bar_chart),
              title: const Text('Daily sales'),
              onTap: () {
                close();
                Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => StallSalesScreen(
                      stall: stall,
                      appData: widget.appData,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () {
                close();
                Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => SettingsScreen(
                      email: widget.email,
                      onSignOut: widget.onSignOut,
                      profileMetadata: widget.profileMetadata,
                      appData: widget.appData,
                      stall: stall,
                    ),
                  ),
                );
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
        builder: (context, orders, connection) => Stack(
          children: [
            Align(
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
                    FoodImage(
                      imageUrl: stall.imageUrl,
                      height: 145,
                    ),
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
                          child: Text(
                            'Orders Overview',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh order counts',
                          onPressed: () =>
                              _orderCounts.currentState?._refresh(),
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    if (connection != null)
                      Text(
                        connection,
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 8),
                    _orderPreviewSection(context, orders, 'placed'),
                    _orderPreviewSection(context, orders, 'preparing'),
                    _orderPreviewSection(context, orders, 'ready'),
                    const SizedBox(height: 12),
                    Text(
                      'Quick Access',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _togglePanel('orders'),
                          icon: const Icon(
                            Icons.receipt_long_outlined,
                          ),
                          label: const Text('Stall Orders'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _togglePanel('menu'),
                          icon: const Icon(Icons.edit_note),
                          label: const Text('Manage Menu'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              _savingPause ? null : _toggleOrders,
                          icon: Icon(
                            stall.ordersPaused
                                ? Icons.play_arrow
                                : Icons.pause,
                          ),
                          label: Text(
                            stall.ordersPaused
                                ? 'Resume orders'
                                : 'Pause orders',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Today’s Summary',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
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
            Positioned.fill(
              child: _slidePanel(context, orders),
            ),
          ],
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
  State<_PendingApprovalScreen> createState() =>
      _PendingApprovalScreenState();
}

class _PendingApprovalScreenState
    extends State<_PendingApprovalScreen> {
  bool _refreshing = false;
  String? _refreshMessage;

  late final _stallName =
      TextEditingController(text: widget.requestedName);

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

      if (mounted) {
        setState(() => _declineReason = reason);
      }
    } catch (_) {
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
      if (mounted) {
        setState(() => _savingName = false);
      }
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _refreshing = true;
      _refreshMessage = null;
    });

    try {
      await widget.onRefreshApproval!();

      if (mounted) {
        await _loadDecision();
      }

      if (mounted) {
        setState(() {
          _refreshMessage ??= _declineReason == null
              ? 'Still awaiting approval.'
              : null;
        });
      }
    } catch (_) {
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
                      declined
                          ? 'Request declined'
                          : 'Account Pending',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(_declineReason ?? widget.message),
                    const SizedBox(height: 8),
                    Text(
                      widget.email,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 20),
                    if (widget.onSaveStallName != null) ...[
                      TextField(
                        controller: _stallName,
                        enabled: !busy,
                        maxLength: 80,
                        textCapitalization:
                            TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Stall name',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      FilledButton(
                        onPressed: busy ||
                                _stallName.text.trim().isEmpty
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
                          _refreshing
                              ? 'Checking approval…'
                              : 'Check approval',
                        ),
                      ),
                    if (_refreshMessage case final message?) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(message),
                      ),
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
