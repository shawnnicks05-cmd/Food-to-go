import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';

import '../models/food_stall.dart';
import '../services/app_data.dart';

class StallSalesScreen extends StatefulWidget {
  const StallSalesScreen({
    super.key,
    required this.stall,
    required this.appData,
  });

  final FoodStall stall;
  final AppData appData;

  @override
  State<StallSalesScreen> createState() => _StallSalesScreenState();
}

class _StallSalesScreenState extends State<StallSalesScreen> {
  late var _sales = widget.appData.loadDailySales(widget.stall.id);

  void _refresh() {
    setState(() {
      _sales = widget.appData.loadDailySales(widget.stall.id);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Daily sales'),
      actions: [
        IconButton(
          onPressed: _refresh,
          tooltip: 'Refresh sales',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder(
      future: _sales,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final sales = snapshot.data;
        if (sales == null) {
          return PageNotice(
            icon: Icons.receipt_long_outlined,
            message: 'Could not load sales.',
            onRetry: _refresh,
          );
        }

        final items = (sales['items'] as List).cast<Map<String, dynamic>>();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              title: Text(widget.stall.name),
              subtitle: const Text('Today · Philippine time'),
            ),
            ListTile(
              title: const Text('Completed orders'),
              trailing: Text('${sales['orders']}'),
            ),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                title: const Text('Sales total'),
                trailing: Text(
                  '₱${(sales['total'] as num).toStringAsFixed(2)}',
                ),
              ),
            ),
            const Divider(),
            const ListTile(title: Text('Most ordered items')),
            if (items.isEmpty)
              const ListTile(title: Text('No completed orders today.')),
            for (final item in items)
              ListTile(
                title: Text(item['food_name'] as String),
                trailing: Text('${item['units']}'),
              ),
          ],
        );
      },
    ),
  );
}
