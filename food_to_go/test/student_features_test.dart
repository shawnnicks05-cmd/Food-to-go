import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_to_go/models/food_item.dart';
import 'package:food_to_go/models/food_stall.dart';
import 'package:food_to_go/models/pickup_order.dart';
import 'package:food_to_go/screens/notifications_screen.dart';
import 'package:food_to_go/screens/reports_concerns_screen.dart';
import 'package:food_to_go/services/app_data.dart';

class _StudentData extends AppData {
  _StudentData() : super.withStalls([]);

  bool productSeen = false;
  bool orderReady = false;
  String? submittedSubject;

  @override
  Future<List<PickupOrder>> loadReadyOrders() async => [
    if (orderReady)
      PickupOrder.fromMap({
        'order_id': '12345678-1234-1234-1234-123456789012',
        'ticket_number': 42,
        'stall_name': 'Campus Cafe',
        'created_at': '2026-11-23T09:00:00Z',
        'payment_method': 'Cash on Pickup',
        'status': 'ready',
        'items': <Map<String, dynamic>>[],
      }),
  ];

  @override
  Future<List<PickupOrder>> loadPickupOrders({String? stallId}) =>
      loadReadyOrders();

  @override
  Future<List<Map<String, dynamic>>> loadRecentProducts({int days = 7}) async =>
      [
        {'id': 'rice', 'name': 'Rice Bowl', 'seen': productSeen},
      ];

  @override
  Future<(FoodItem, FoodStall)> loadNotifiedProduct(String id) async {
    final food = FoodItem(
      id: id,
      name: 'Rice Bowl',
      description: '',
      imageUrl: '',
      soloPrice: 50,
      mealPrice: 75,
    );
    return (
      food,
      FoodStall(
        id: 'cafe',
        name: 'Cafe',
        description: '',
        imageUrl: '',
        menu: [food],
      ),
    );
  }

  @override
  Future<void> markProductSeen(String id) async => productSeen = true;

  @override
  Future<void> submitFeedback({
    required String kind,
    required String subject,
    required String description,
    String? stallId,
  }) async {
    expect(kind, 'Report');
    expect(description, 'Please check the menu.');
    submittedSubject = subject;
  }
}

void main() {
  testWidgets('new product opens its details and clears the badge', (
    tester,
  ) async {
    final data = _StudentData();
    addTearDown(data.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(actions: [NotificationButton(appData: data)]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rice Bowl'));
    await tester.pumpAndSettle();
    expect(find.text('Customize Order'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
  });

  testWidgets('a pickup-ready alert opens My Orders', (tester) async {
    final data = _StudentData()..orderReady = true;
    addTearDown(data.dispose);
    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(appData: data)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Campus Cafe · #42'), findsOneWidget);
    await tester.tap(find.text('Ready for pickup'));
    await tester.pumpAndSettle();
    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Ready for pickup'), findsOneWidget);
  });

  testWidgets('student report is sent with the entered details', (
    tester,
  ) async {
    final data = _StudentData();
    addTearDown(data.dispose);
    await tester.pumpWidget(
      MaterialApp(home: ReportsConcernsScreen(appData: data)),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Subject'),
      'Menu issue',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Description'),
      'Please check the menu.',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(data.submittedSubject, 'Menu issue');
    expect(find.text('Sent to the administrator.'), findsOneWidget);
  });
}
