import 'package:flutter_test/flutter_test.dart';
import 'package:food_to_go/account_type.dart';
import 'package:food_to_go/home_screen.dart';
import 'package:food_to_go/models/cart_item.dart';
import 'package:food_to_go/models/food_item.dart';
import 'package:food_to_go/models/food_stall.dart';
import 'package:food_to_go/screens/product_detail_screen.dart';
import 'package:food_to_go/services/app_data.dart';
import 'package:material_ui/material_ui.dart';

class _SavedChoices extends AppData {
  _SavedChoices(FoodStall stall) : super.withStalls([stall]);

  @override
  bool hasLiked(String stallId) => stallId == 'stall';

  @override
  bool isFavorite(String foodId) => foodId == 'food';

  @override
  List<FoodItem> get favorites => [getFood('food')!];
}

void main() {
  final food = FoodItem(
    id: 'food',
    name: 'Rice bowl',
    description: '',
    imageUrl: '',
    soloPrice: null,
    mealPrice: 95,
  );
  final stall = FoodStall(
    id: 'stall',
    name: 'Campus Kitchen',
    description: '',
    imageUrl: '',
    menu: [food],
  );

  testWidgets('favorites show saved food and stalls separately', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 1250));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final appData = _SavedChoices(stall);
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

    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Stalls'), findsOneWidget);
    expect(find.text(food.name), findsOneWidget);
    expect(find.text(stall.name), findsWidgets);

    await tester.tap(find.byTooltip('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text(food.name), findsOneWidget);
    await tester.tap(find.text('Stalls'));
    await tester.pumpAndSettle();
    expect(find.text(stall.name), findsOneWidget);
    expect(find.text(food.name), findsNothing);
  });

  testWidgets('meal-only food offers only the meal price', (tester) async {
    final appData = AppData.withStalls([stall]);
    await tester.pumpWidget(
      MaterialApp(
        home: ProductDetailScreen(food: food, stall: stall, appData: appData),
      ),
    );

    expect(find.text('Solo'), findsNothing);
    expect(find.text('Meal'), findsOneWidget);
    appData.cart.addItem(food, PurchaseType.solo, 1);
    expect(appData.cart.items, isEmpty);
    appData.cart.addItem(food, PurchaseType.meal, 2);
    expect(appData.cart.totalPrice, 190);
    expect(appData.cart.addItem(food, PurchaseType.meal, 98), 97);
    expect(appData.cart.addItem(food, PurchaseType.meal, 1), 0);
    expect(appData.cart.items.single.quantity, 99);
  });
}
