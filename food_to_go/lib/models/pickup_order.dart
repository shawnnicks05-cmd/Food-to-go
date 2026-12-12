class PickupOrder {
  PickupOrder.fromMap(Map<String, dynamic> row)
    : id = row['order_id'] as String,
      ticketNumber = row['ticket_number'] as int?,
      stallName = row['stall_name'] as String,
      createdAt = DateTime.parse(row['created_at'] as String).toLocal(),
      paymentMethod = row['payment_method'] as String,
      status = row['status'] as String,
      items = (row['items'] as List).cast<Map<String, dynamic>>();

  final String id;
  final int? ticketNumber;
  final String stallName;
  final DateTime createdAt;
  final String paymentMethod;
  final String status;
  final List<Map<String, dynamic>> items;

  String get code => ticketNumber?.toString() ?? '—';
  String? get stallId => items.firstOrNull?['stall_id'] as String?;

  Object get stallKey => stallId ?? stallName;

  String get statusLabel => switch (status) {
    'placed' => 'Order placed',
    'preparing' => 'Preparing',
    'ready' => 'Ready for pickup',
    'completed' => 'Picked up',
    'cancelled' => 'Cancelled',
    _ => status,
  };

  String? get nextAction => switch (status) {
    'placed' => 'Start preparing',
    'preparing' => 'Mark ready',
    'ready' => 'Confirm pickup',
    _ => null,
  };
}
