import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_data.dart';
import '../models/pickup_order.dart';
import 'orders_screen.dart';
import 'product_detail_screen.dart';

class NotificationButton extends StatefulWidget {
  const NotificationButton({
    super.key,
    required this.appData,
    this.inDrawer = false,
  });

  final AppData appData;
  final bool inDrawer;

  @override
  State<NotificationButton> createState() => _NotificationButtonState();
}

class _NotificationButtonState extends State<NotificationButton> {
  Timer? _timer;
  int _unseen = 0;
  bool _loading = false;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_open && ModalRoute.isCurrentOf(context) == true) _refresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final (products, readyOrders) = await (
        widget.appData.loadRecentProducts(),
        widget.appData.loadReadyOrders(),
      ).wait;
      if (mounted) {
        setState(
          () => _unseen =
              products.where((item) => item['seen'] != true).length +
              readyOrders.length,
        );
      }
    } catch (_) {
      // Opening Notifications shows the error and lets the user retry.
    } finally {
      _loading = false;
    }
  }

  Future<void> _openNotifications() async {
    if (_open) return;
    _open = true;
    final navigator = Navigator.of(context);
    final appData = widget.appData;
    if (widget.inDrawer) navigator.pop();
    await navigator.push<void>(
      MaterialPageRoute(builder: (_) => NotificationsScreen(appData: appData)),
    );
    _open = false;
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Badge(
      isLabelVisible: _unseen > 0,
      label: Text('$_unseen'),
      child: const Icon(Icons.notifications_none),
    );
    if (widget.inDrawer) {
      return ListTile(
        leading: icon,
        title: const Text('Notifications'),
        onTap: _openNotifications,
      );
    }
    return IconButton(
      tooltip: 'Notifications',
      onPressed: _openNotifications,
      icon: icon,
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.appData});

  final AppData appData;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<(List<Map<String, dynamic>>, List<PickupOrder>)> _products;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _products = _loadNotifications();
  }

  Future<(List<Map<String, dynamic>>, List<PickupOrder>)>
  _loadNotifications() => (
    widget.appData.loadRecentProducts(),
    widget.appData.loadReadyOrders(),
  ).wait;

  void _reload() {
    final products = _loadNotifications();
    setState(() {
      _products = products;
    });
  }

  Future<void> _openProduct(Map<String, dynamic> product) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final id = product['id'] as String;
      final (food, stall) = await widget.appData.loadNotifiedProduct(id);
      if (!mounted) return;
      await widget.appData.markProductSeen(id);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ProductDetailScreen(
            food: food,
            stall: stall,
            appData: widget.appData,
          ),
        ),
      );
      if (mounted) _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to open product. $error')),
        );
        _reload();
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _opening ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<(List<Map<String, dynamic>>, List<PickupOrder>)>(
        future: _products,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('Unable to load notifications. Try again'),
              ),
            );
          }
          final (products, readyOrders) = snapshot.data!;
          if (products.isEmpty && readyOrders.isEmpty) {
            return const Center(child: Text('No notifications yet.'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final order in readyOrders)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.takeout_dining_outlined),
                    title: const Text('Ready for pickup'),
                    subtitle: Text(
                      '${order.stallName} · #${order.id.substring(0, 8)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OrdersScreen(appData: widget.appData),
                        ),
                      );
                      if (mounted) _reload();
                    },
                  ),
                ),
              for (final product in products)
                Card(
                  child: ListTile(
                    leading: Icon(
                      product['seen'] == true
                          ? Icons.notifications_none
                          : Icons.fiber_new_outlined,
                    ),
                    title: Text(product['name'] as String),
                    subtitle: Text(
                      (product['food_stalls'] as Map?)?['name'] as String? ??
                          'Food Stall',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _opening ? null : () => _openProduct(product),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
