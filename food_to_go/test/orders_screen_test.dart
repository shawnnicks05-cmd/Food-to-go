import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_to_go/models/pickup_order.dart';
import 'package:food_to_go/models/cart_item.dart';
import 'package:food_to_go/models/food_item.dart';
import 'package:food_to_go/screens/orders_screen.dart';
import 'package:food_to_go/services/app_data.dart';

class TestOrderData extends AppData {
  String status = 'preparing';
  bool hidden = false;

  @override
  Future<List<PickupOrder>> loadPickupOrders({String? stallId}) async => [
    if (!hidden)
      PickupOrder.fromMap({
        'order_id': '12345678-1234-1234-1234-123456789012',
        'ticket_number': 42,
        'stall_name': 'Campus Cafe',
        'created_at': '2026-11-23T09:00:00Z',
        'payment_method': 'Cash on Pickup',
        'status': status,
        'items': [
          {
            'name': 'Coffee',
            'type': 'solo',
            'quantity': 1,
            'subtotal': 50,
            'stall_id': 'cafe',
          },
        ],
      }),
  ];

  @override
  Future<void> managePickupTicket({
    required PickupOrder order,
    required String stallId,
    required bool staff,
    required String action,
  }) async {
    expect(stallId, 'cafe');
    expect(staff, isFalse);
    expect(order.ticketNumber, 42);
    if (action == 'cancel') {
      status = 'cancelled';
    } else {
      expect(action, 'hide');
      hidden = true;
    }
  }

  @override
  Future<({int added, bool pricesChanged})> addOrderItemsToCart(
    PickupOrder order,
  ) async {
    expect(order.status, 'completed');
    cart.addItem(
      FoodItem(
        id: 'coffee',
        name: 'Coffee',
        description: '',
        imageUrl: '',
        soloPrice: 60,
        mealPrice: 80,
      ),
      PurchaseType.solo,
      1,
    );
    return (added: 1, pricesChanged: true);
  }

  @override
  Future<void> advancePickupOrder(String stallId, PickupOrder order) async {
    expect(stallId, 'cafe');
    expect(order.status, 'preparing');
    status = 'ready';
  }
}

void main() {
  testWidgets('customer cancels and deletes a numbered ticket', (tester) async {
    final appData = TestOrderData()..status = 'placed';
    addTearDown(appData.dispose);
    await tester.pumpWidget(MaterialApp(home: OrdersScreen(appData: appData)));
    await tester.pumpAndSettle();
    expect(find.textContaining('#42 ·'), findsOneWidget);
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelled'), findsOneWidget);
    await tester.tap(find.text('Delete ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete ticket'));
    await tester.pumpAndSettle();
    expect(find.text('No orders here yet.'), findsOneWidget);
  });

  testWidgets('stall owners can mark an order ready for pickup', (
    tester,
  ) async {
    final appData = TestOrderData();
    addTearDown(appData.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: OrdersScreen(appData: appData, stallId: 'cafe'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark ready'));
    await tester.pumpAndSettle();

    expect(find.text('Ready for pickup'), findsOneWidget);
    expect(find.text('Confirm pickup'), findsOneWidget);
  });

  testWidgets('customers can refresh status and see pickup readiness', (
    tester,
  ) async {
    final appData = TestOrderData();
    addTearDown(appData.dispose);
    await tester.pumpWidget(MaterialApp(home: OrdersScreen(appData: appData)));
    await tester.pumpAndSettle();
    expect(find.text('Preparing'), findsOneWidget);
    expect(find.text('Mark ready'), findsNothing);

    appData.status = 'ready';
    await tester.tap(find.byTooltip('Refresh orders'));
    await tester.pumpAndSettle();

    expect(find.text('Ready for pickup'), findsOneWidget);
    expect(find.text('Confirm pickup'), findsNothing);
  });

  testWidgets('reorder shows the current price and explains the change', (
    tester,
  ) async {
    final appData = TestOrderData()..status = 'completed';
    addTearDown(appData.dispose);
    await tester.pumpWidget(MaterialApp(home: OrdersScreen(appData: appData)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order again'));
    await tester.pumpAndSettle();
    expect(find.text('My Cart'), findsOneWidget);
    expect(
      find.text('Some prices changed since your last order.'),
      findsOneWidget,
    );
    expect(find.text('₱60.00 each'), findsOneWidget);
  });
}
