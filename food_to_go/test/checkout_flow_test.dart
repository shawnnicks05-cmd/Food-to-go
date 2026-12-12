import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_to_go/account_type.dart';
import 'package:food_to_go/home_screen.dart';
import 'package:food_to_go/models/cart_item.dart';
import 'package:food_to_go/models/food_item.dart';
import 'package:food_to_go/models/food_stall.dart';
import 'package:food_to_go/models/pickup_order.dart';
import 'package:food_to_go/services/app_data.dart';
import 'package:food_to_go/screens/checkout_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TestCheckoutData extends AppData {
  TestCheckoutData(super.initialStalls) : super.withStalls();

  List<CartItem> placedItems = [];
  String? payment;
  PostgrestException? failure;

  @override
  Future<PlacedOrder> placeOrder({
    required List<CartItem> items,
    required String paymentMethod,
  }) async {
    if (failure case final error?) throw error;
    placedItems = items;
    payment = paymentMethod;
    return const PlacedOrder(
      id: '12345678-1234-1234-1234-123456789012',
      total: 195,
      itemCount: 3,
      ticketNumber: 42,
    );
  }

  @override
  Future<List<PickupOrder>> loadPickupOrders({String? stallId}) async => [];
}

void main() {
  testWidgets(
    'a missing checkout migration keeps the cart and explains the fix',
    (tester) async {
      final data = TestCheckoutData([])
        ..failure = const PostgrestException(
          code: 'PGRST202',
          message:
              'Could not find the function public.place_numbered_food_order in the schema cache',
        );
      addTearDown(data.dispose);
      data.cart.addItem(
        FoodItem(
          id: 'fruit',
          name: 'Raspberry',
          description: '',
          imageUrl: '',
          soloPrice: 75,
          mealPrice: null,
        ),
        PurchaseType.solo,
        2,
      );
      await tester.pumpWidget(MaterialApp(home: CheckoutScreen(appData: data)));
      await tester.ensureVisible(find.text('Place Order'));
      await tester.tap(find.text('Place Order'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Checkout needs Supabase upgrade 08'),
        findsOneWidget,
      );
      expect(data.cart.totalItems, 2);
    },
  );

  testWidgets('mobile checkout combines food from two stalls', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FoodStall stall(String name, String food, double solo, double meal) =>
        FoodStall(
          id: name,
          name: name,
          description: '',
          imageUrl: '',
          menu: [
            FoodItem(
              id: food,
              name: food,
              description: '',
              imageUrl: '',
              soloPrice: solo,
              mealPrice: meal,
            ),
          ],
        );

    final appData = TestCheckoutData([
      stall('Campus Cafe', 'Coffee', 50, 85),
      stall('Campus Grill', 'Burger', 70, 95),
    ]);
    addTearDown(appData.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'student@usjr.edu.ph',
          accountType: AccountType.regular,
          storefrontId: null,
          appData: appData,
        ),
      ),
    );

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openFood(String stallName, String foodName) async {
      final stallLabel = find.descendant(
        of: find.byType(Card),
        matching: find.text(stallName),
      );
      await tester.scrollUntilVisible(
        stallLabel,
        160,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(stallLabel);
      final foodLabel = find.text(foodName);
      await tester.scrollUntilVisible(foodLabel, 120);
      await tap(foodLabel);
    }

    await tap(find.byTooltip('Open navigation menu'));
    await tap(find.text('See all stalls'));
    await openFood('Campus Cafe', 'Coffee');
    await tester.scrollUntilVisible(find.byIcon(Icons.add), 120);
    await tap(find.byIcon(Icons.add));
    await tap(find.text('Add to Cart'));
    expect(find.text('Coffee added to cart.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Coffee added to cart.'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openFood('Campus Grill', 'Burger');
    await tester.scrollUntilVisible(find.text('Meal'), 120);
    await tap(find.text('Meal'));
    await tap(find.text('Add to Cart'));
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold)),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(find.byTooltip('Cart'));

    expect(find.text('₱195.00'), findsOneWidget);
    expect(find.byTooltip('Increase quantity'), findsNothing);
    await tap(find.text('Edit items'));
    await tap(find.byTooltip('Increase quantity').first);
    expect(appData.cart.totalItems, 4);
    await tap(find.byTooltip('Decrease quantity').first);
    await tap(find.text('Done'));
    expect(find.text('₱195.00'), findsOneWidget);
    await tap(find.text('Proceed to Checkout'));
    await tester.scrollUntilVisible(find.text('Pay at Stall'), 120);
    await tap(find.text('Pay at Stall'));
    await tester.scrollUntilVisible(find.text('Place Order'), 120);
    await tap(find.text('Place Order'));

    expect(find.text('Order #42'), findsOneWidget);
    expect(find.text('Payment: Pay at Stall'), findsOneWidget);
    expect(appData.cart.items, isEmpty);
    expect(appData.payment, 'Pay at Stall');
    expect(appData.placedItems.map((item) => item.food.id), [
      'Coffee',
      'Burger',
    ]);
    expect(appData.placedItems.map((item) => item.quantity), [2, 1]);

    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Order #42'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Order #42'), findsNothing);
    expect(find.text('Best Sellers'), findsOneWidget);
  });
}
