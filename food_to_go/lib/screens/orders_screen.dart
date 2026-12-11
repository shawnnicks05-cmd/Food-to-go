import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';

import '../models/pickup_order.dart';
import '../services/app_data.dart';
import 'cart_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    required this.appData,
    this.stallId,
    this.initialStatus,
    this.focusOrder,
  });

  final AppData appData;
  final String? stallId;
  final String? initialStatus;
  final PickupOrder? focusOrder;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<PickupOrder>? _orders;
  String? _error;
  bool _loading = false;
  bool _saving = false;
  Timer? _refreshTimer;
  late String _status = widget.initialStatus ?? 'all';

  bool _isFocused(PickupOrder order) {
    final focus = widget.focusOrder;
    return focus != null &&
        order.id == focus.id &&
        order.stallKey == focus.stallKey;
  }

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_saving || ModalRoute.of(context)?.isCurrent != true) return;
      _loadOrders();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final orders = await widget.appData.loadPickupOrders(
        stallId: widget.stallId,
      );
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to load orders: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _advanceOrder(PickupOrder order) async {
    final stallId = widget.stallId;
    if (stallId == null || _loading || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.appData.advancePickupOrder(stallId, order);
      if (mounted) await _loadOrders();
    } catch (error) {
      if (!mounted) return;
      await _loadOrders();
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Unable to update order: $error')),
          );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _orderAgain(PickupOrder order) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final result = await widget.appData.addOrderItemsToCart(order);
      if (!mounted) return;
      final original = order.items.fold<int>(
        0,
        (sum, item) => sum + (item['quantity'] as int),
      );
      if (result.added == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The items from this order are unavailable.'),
          ),
        );
        return;
      }
      final notices = [
        if (result.added < original) 'Some items could not be added.',
        if (result.pricesChanged) 'Some prices changed since your last order.',
      ];
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => CartScreen(
            appData: widget.appData,
            notice: notices.isEmpty ? null : notices.join(' '),
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unable to reorder: $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    final visible = (orders ?? <PickupOrder>[])
        .where((order) => _status == 'all' || order.status == _status)
        .toList();
    final index = visible.indexWhere(_isFocused);
    if (index > 0) visible.insert(0, visible.removeAt(index));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.stallId == null ? 'My Orders' : 'Stall Orders'),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: _loading || _saving ? null : _loadOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: orders == null && _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) Text(_error!),
                if (widget.stallId != null)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (value, label) in [
                        ('all', 'All'),
                        ('placed', 'New'),
                        ('preparing', 'Preparing'),
                        ('ready', 'Ready'),
                        ('completed', 'Picked up'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _status == value,
                          onSelected: (_) => setState(() => _status = value),
                        ),
                    ],
                  ),
                if (visible.isEmpty && _error == null)
                  const Text('No orders here yet.'),
                for (final order in visible) _orderCard(context, order),
              ],
            ),
    );
  }

  Widget _orderCard(BuildContext context, PickupOrder order) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatShortDate(order.createdAt);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(order.createdAt),
    );
    final action = order.nextAction;
    return Card(
      color: _isFocused(order)
          ? Theme.of(context).colorScheme.primaryContainer
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              order.stallName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('#${order.code} · $date $time'),
            const SizedBox(height: 8),
            StatusLabel(order.statusLabel, attention: order.status == 'ready'),
            const SizedBox(height: 8),
            Text(order.paymentMethod),
            const Divider(),
            for (final item in order.items)
              Text(
                '${item['quantity']} × ${item['name']} (${item['type']}) · ₱${(item['subtotal'] as num).toStringAsFixed(2)}',
              ),
            if (widget.stallId == null && order.status == 'completed')
              OutlinedButton(
                onPressed: _saving ? null : () => _orderAgain(order),
                child: const Text('Order again'),
              ),
            if (widget.stallId != null && action != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving || _loading
                    ? null
                    : () => _advanceOrder(order),
                child: Text(action),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
