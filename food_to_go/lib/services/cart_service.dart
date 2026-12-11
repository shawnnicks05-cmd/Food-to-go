import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/food_item.dart';

class CartService extends ChangeNotifier {
  static const maxItemQuantity = 99;

  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);

  int get totalItems {
    return _items.fold(0, (total, item) => total + item.quantity);
  }

  double get totalPrice {
    return _items.fold(0, (total, item) => total + item.subtotal);
  }

  int addItem(FoodItem food, PurchaseType type, int quantity) {
    final price = type == PurchaseType.meal ? food.mealPrice : food.soloPrice;
    if (quantity < 1 || price == null) return 0;

    final index = _items.indexWhere(
      (item) => item.food.id == food.id && item.purchaseType == type,
    );

    final currentQuantity = index == -1 ? 0 : _items[index].quantity;
    final added = quantity.clamp(0, maxItemQuantity - currentQuantity);
    if (added == 0) return 0;
    if (index != -1) {
      final existing = _items[index];

      _items[index] = CartItem(
        food: food,
        purchaseType: type,
        quantity: existing.quantity + added,
      );
    } else {
      _items.add(CartItem(food: food, purchaseType: type, quantity: added));
    }

    notifyListeners();
    return added;
  }

  void updateQuantity(int index, int quantity) {
    if (index < 0 || index >= _items.length) return;

    if (quantity <= 0) {
      removeItem(index);
      return;
    }

    _items[index] = _items[index].copyWith(
      quantity: quantity.clamp(1, maxItemQuantity),
    );

    notifyListeners();
  }

  void removeItem(int index) {
    if (index < 0 || index >= _items.length) return;

    _items.removeAt(index);
    notifyListeners();
  }

  void clearCart() {
    _items.clear();
    notifyListeners();
  }
}
