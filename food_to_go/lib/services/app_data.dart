import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/cart_item.dart';
import '../models/food_item.dart';
import '../models/food_stall.dart';
import '../models/pickup_order.dart';
import 'cart_service.dart';

class AppData extends ChangeNotifier {
  static const _foodImagesBucket = 'food-images';
  static const _profileImagesBucket = 'profile-images';

  AppData({SupabaseClient? client}) : this._(client, []);

  AppData.withStalls(List<FoodStall> initialStalls)
    : this._(null, initialStalls);

  AppData._(this._client, this._stalls) {
    cart.addListener(notifyListeners);
  }

  final SupabaseClient? _client;
  final CartService cart = CartService();
  final List<FoodStall> _stalls;
  final Set<String> _favoriteIds = {};
  final Set<String> _likedStalls = {};

  final Set<(String, String)> _pendingLikes = {};
  int _loadGeneration = 0;
  String? _userId;
  String? _storefrontId;
  bool _canManageStorefront = false;
  String? _loadError;
  bool _isLoading = false;
  bool _hasLoaded = false;

  List<FoodStall> get stalls => List.unmodifiable(_stalls);
  List<FoodStall> get availableStalls => stalls;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;

  bool canManageStorefront(String stallId) =>
      _client == null || (_storefrontId == stallId && _canManageStorefront);

  static const _loadTimeout = Duration(seconds: 20);

  FoodStall? getStall(String id) {
    for (final stall in _stalls) {
      if (stall.id == id) return stall;
    }
    return null;
  }

  FoodItem? getFood(String foodId) {
    for (final stall in _stalls) {
      for (final food in stall.menu) {
        if (food.id == foodId) return food;
      }
    }
    return null;
  }

  bool isFavorite(String foodId) => _favoriteIds.contains(foodId);

  List<FoodItem> get favorites =>
      _favoriteIds.map(getFood).whereType<FoodItem>().toList(growable: false);

  bool hasLiked(String stallId) => _likedStalls.contains(stallId);

  int likesFor(String stallId) => getStall(stallId)?.likeCount ?? 0;

  Future<void> setUser(
    String? userId, {
    String? storefrontId,
    bool force = false,
  }) async {
    if (_client == null) return;

    if (!force &&
        _userId == userId &&
        _storefrontId == storefrontId &&
        (userId == null || _hasLoaded || _isLoading)) {
      return;
    }

    final generation = ++_loadGeneration;
    final accountChanged = _userId != userId;

    _userId = userId;
    _storefrontId = storefrontId;
    _canManageStorefront = false;
    _hasLoaded = false;

    if (accountChanged) {
      _stalls.clear();
      cart.clearCart();
    }

    _favoriteIds.clear();
    _likedStalls.clear();
    _loadError = null;

    if (userId == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>([
        _client.from('food_stalls').select().order('name'),
        _client.from('food_items').select().order('name'),
        _client.from('favorites').select('food_item_id').eq('user_id', userId),
        _client.from('stall_likes').select('stall_id').eq('user_id', userId),
        if (storefrontId != null)
          _client.rpc<bool>(
            'can_manage_storefront',
            params: {'p_stall_id': storefrontId},
          ),
      ]).timeout(_loadTimeout);

      final stallRows = results[0] as List<Map<String, dynamic>>;
      final foodRows = results[1] as List<Map<String, dynamic>>;
      final favoriteRows = results[2] as List<Map<String, dynamic>>;
      final likeRows = results[3] as List<Map<String, dynamic>>;

      if (_loadGeneration != generation) return;

      final menuByStall = <String, List<FoodItem>>{};

      for (final row in foodRows) {
        final item = FoodItem.fromMap(row);
        menuByStall.putIfAbsent(row['stall_id'] as String, () => []).add(item);
      }

      _stalls
        ..clear()
        ..addAll(
          stallRows.map(
            (row) => FoodStall.fromMap(row, menu: menuByStall[row['id']] ?? []),
          ),
        );

      _favoriteIds.addAll(
        favoriteRows.map((row) => row['food_item_id'] as String),
      );

      _likedStalls.addAll(likeRows.map((row) => row['stall_id'] as String));

      _canManageStorefront = storefrontId != null && results[4] == true;

      _hasLoaded = true;
    } on TimeoutException {
      if (_loadGeneration == generation) {
        _loadError =
            'Supabase did not respond within 20 seconds. Check your internet '
            'connection, Supabase project status, and database policies, then retry.';
      }
    } on PostgrestException catch (error) {
      if (_loadGeneration == generation && error.code == 'PGRST205') {
        _loadError =
            'A required Supabase table is missing from the API schema. Run '
            'food_to_go/supabase/schema.sql in the Supabase SQL Editor. If the '
            'table already exists, run: NOTIFY pgrst, \'reload schema\';';
      } else if (_loadGeneration == generation) {
        final message = error.message.toLowerCase();

        _loadError =
            message.contains('permission denied') &&
                message.contains('favorites')
            ? 'Supabase denied access to your favorites table. Run '
                  'GRANT SELECT, INSERT, DELETE ON public.favorites TO authenticated; '
                  'in the Supabase SQL Editor, then tap Try again.'
            : 'Supabase data request failed: ${error.message}';
      }
    } catch (error) {
      if (_loadGeneration == generation) {
        _loadError = 'Supabase data request failed: $error';
      }
    } finally {
      if (_loadGeneration == generation) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> retryLoad() async {
    final userId = _userId;

    if (userId != null) {
      await setUser(userId, storefrontId: _storefrontId, force: true);
    }
  }

  Future<List<PendingStallAccount>> loadPendingStallAccounts() async {
    final response = await _requireClient().rpc('list_storefront_requests');

    if (response is! List) {
      throw const FormatException(
        'Supabase returned an invalid pending-account list.',
      );
    }

    return response.map((row) {
      if (row is! Map || row['user_id'] is! String || row['email'] is! String) {
        throw const FormatException(
          'Supabase returned an incomplete pending account.',
        );
      }

      return PendingStallAccount(
        userId: row['user_id'] as String,
        email: row['email'] as String,
        createdAt: DateTime.tryParse(
          row['created_at'] as String? ?? '',
        )?.toLocal(),
        needsReview: row['needs_review'] == true,
        requestedName: (row['requested_name'] as String?)?.trim(),
      );
    }).toList();
  }

  Future<void> approveRequestedStorefront(PendingStallAccount account) async {
    await _requireClient().rpc<void>(
      'approve_requested_storefront',
      params: {
        'p_user_id': account.userId,
        'p_expected_name': account.requestedName?.trim(),
      },
    );
  }

  Future<List<FoodStall>> loadUnassignedStorefronts() async {
    final rows = await _requireClient()
        .rpc<List<dynamic>>('list_available_storefronts')
        .timeout(_loadTimeout);
    return [
      for (final row in rows)
        FoodStall.fromMap(row as Map<String, dynamic>, menu: []),
    ];
  }

  Future<void> approveUnnamedStorefront(
    String userId, {
    String? newName,
    String? existingId,
  }) async {
    final client = _requireClient();
    await client
        .rpc<void>(
          existingId == null
              ? 'approve_with_new_storefront'
              : 'approve_food_stall_account',
          params: {
            'p_user_id': userId,
            if (existingId == null)
              'p_name': newName
            else
              'p_stall_id': existingId,
          },
        )
        .timeout(_loadTimeout);
  }

  Future<void> declineStorefrontRequest(String userId, String reason) async {
    await _requireClient()
        .rpc<void>(
          'decline_storefront_request',
          params: {'p_user_id': userId, 'p_reason': reason},
        )
        .timeout(_loadTimeout);
  }

  Future<String?> loadStorefrontDeclineReason() async {
    try {
      return await _requireClient()
          .rpc<String?>('my_storefront_decline_reason')
          .timeout(_loadTimeout);
    } on PostgrestException catch (error) {
      if (error.code != 'PGRST202') rethrow;
      return null;
    }
  }

  Future<void> updateRequestedStallName(String name) async {
    final client = _requireClient();
    try {
      await client
          .rpc<void>('submit_storefront_request_name', params: {'p_name': name})
          .timeout(_loadTimeout);
    } on PostgrestException catch (error) {
      if (error.code != 'PGRST202') rethrow;
      if (await loadStorefrontDeclineReason() != null) {
        throw StateError(
          'Ask the administrator to update the database before resubmitting.',
        );
      }

      // Older databases read the requested name directly from Auth metadata.
      await client.auth
          .updateUser(UserAttributes(data: {'requested_stall_name': name}))
          .timeout(_loadTimeout);
      return;
    }
    await client.auth.refreshSession().timeout(_loadTimeout);
  }

  Future<Map<String, dynamic>> loadFavoriteDashboard() async {
    final result = await _requireClient()
        .rpc<Map<String, dynamic>>('favorite_dashboard')
        .timeout(_loadTimeout);
    return result;
  }

  Future<void> submitFeedback({
    required String kind,
    required String subject,
    required String description,
    String? stallId,
  }) async {
    await _requireClient().from('student_feedback').insert({
      'kind': kind,
      'subject': subject,
      'description': description,
      'stall_id': stallId,
    });
  }

  Future<List<Map<String, dynamic>>> loadFeedback(String kind) async {
    return await _requireClient()
        .from('student_feedback')
        .select(
          'id, subject, description, status, created_at, food_stalls(name)',
        )
        .eq('kind', kind)
        .isFilter('archived_at', null)
        .order('created_at', ascending: false)
        .timeout(_loadTimeout);
  }

  Future<List<Map<String, dynamic>>> loadArchivedFeedback() async {
    return await _requireClient()
        .from('student_feedback')
        .select(
          'id, kind, subject, description, status, created_at, archived_at, food_stalls(name)',
        )
        .not('archived_at', 'is', null)
        .order('archived_at', ascending: false)
        .timeout(_loadTimeout);
  }

  Future<void> manageFeedbackTicket(String id, String action) async {
    await _requireClient()
        .rpc<void>(
          'manage_feedback_ticket',
          params: {'p_id': id, 'p_action': action},
        )
        .timeout(_loadTimeout);
  }

  Future<List<Map<String, dynamic>>> loadMyFeedback() async {
    final client = _requireClient();
    final userId = _requireUser();
    return await client
        .from('student_feedback')
        .select('kind, subject, description, status, food_stalls(name)')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .timeout(_loadTimeout);
  }

  Future<void> updateFeedbackStatus(String id, String status) async {
    await _requireClient()
        .from('student_feedback')
        .update({'status': status})
        .eq('id', id)
        .select('id')
        .single();
  }

  Future<void> toggleFavorite(String foodId) async {
    final client = _requireClient();
    final userId = _requireUser();

    if (_favoriteIds.contains(foodId)) {
      await client
          .from('favorites')
          .delete()
          .eq('user_id', userId)
          .eq('food_item_id', foodId);

      _favoriteIds.remove(foodId);
    } else {
      await client.from('favorites').insert({
        'user_id': userId,
        'food_item_id': foodId,
      });

      _favoriteIds.add(foodId);
    }

    notifyListeners();
  }

  bool isUpdatingLike(String stallId) {
    final userId = _userId;

    return userId != null && _pendingLikes.contains((userId, stallId));
  }

  Future<void> toggleStallLike(String stallId) async {
    final client = _requireClient();
    final userId = _requireUser();
    final stall = getStall(stallId);

    if (stall == null) {
      throw StateError('Food stall "$stallId" was not found.');
    }

    final operation = (userId, stallId);

    if (!_pendingLikes.add(operation)) return;

    final generation = _loadGeneration;
    final wasLiked = hasLiked(stallId);

    notifyListeners();

    try {
      if (wasLiked) {
        await client
            .from('stall_likes')
            .delete()
            .eq('user_id', userId)
            .eq('stall_id', stallId);
      } else {
        await client
            .from('stall_likes')
            .upsert(
              {'user_id': userId, 'stall_id': stallId},
              onConflict: 'user_id,stall_id',
              ignoreDuplicates: true,
            );
      }

      if (generation != _loadGeneration) return;

      if (wasLiked) {
        _likedStalls.remove(stallId);

        if (stall.likeCount > 0) {
          stall.likeCount--;
        }
      } else {
        _likedStalls.add(stallId);
        stall.likeCount++;
      }
    } finally {
      _pendingLikes.remove(operation);

      if (_userId == userId) {
        notifyListeners();
      }
    }
  }

  Future<void> addFood(String stallId, FoodItem food) async {
    final client = _requireClient();
    final stall = getStall(stallId);

    if (stall == null) {
      throw StateError('Food stall "$stallId" was not found.');
    }

    final row = await client
        .from('food_items')
        .insert(food.toInsertMap(stallId))
        .select()
        .single();

    stall.menu.add(FoodItem.fromMap(row));
    notifyListeners();
  }

  Future<String> uploadFoodImage({
    required String stallId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final client = _requireClient();
    _requireUser();

    if (getStall(stallId) == null) {
      throw StateError('Food stall "$stallId" was not found.');
    }

    final extension = fileName.split('.').last.toLowerCase();
    final contentType = _imageContentType(fileName, bytes);

    final path = '$stallId/${DateTime.now().microsecondsSinceEpoch}.$extension';

    await client.storage
        .from(_foodImagesBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );

    return client.storage.from(_foodImagesBucket).getPublicUrl(path);
  }

  Future<String> uploadProfileImage({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final client = _requireClient();
    final userId = _requireUser();

    final extension = fileName.split('.').last.toLowerCase();
    final contentType = _imageContentType(fileName, bytes);

    final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$extension';

    await client.storage
        .from(_profileImagesBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );

    return client.storage.from(_profileImagesBucket).getPublicUrl(path);
  }

  Future<void> updatePersonalProfile({
    required String fullName,
    required String phone,
    required String? avatarUrl,
  }) async {
    final client = _requireClient();
    final user = client.auth.currentUser;

    if (user == null) {
      throw StateError('Sign in before updating your profile.');
    }

    await client.auth.updateUser(
      UserAttributes(
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'avatar_url': avatarUrl,
        },
      ),
    );
  }

  Future<void> updateStallProfile({
    required String stallId,
    required String name,
    required String description,
    required String contactPhone,
    required String contactEmail,
    required bool ordersPaused,
    required String? opensAt,
    required String? closesAt,
    required int pickupMinutes,
    String? imageUrl,
  }) async {
    final client = _requireClient();
    final stall = getStall(stallId);

    if (stall == null) {
      throw StateError('Food stall "$stallId" was not found.');
    }

    final row = await client
        .from('food_stalls')
        .update({
          'name': name.trim(),
          'description': description.trim(),
          'contact_phone': contactPhone.trim(),
          'contact_email': contactEmail.trim(),
          'orders_paused': ordersPaused,
          'opens_at': opensAt,
          'closes_at': closesAt,
          'pickup_minutes': pickupMinutes,
          'image_url': ?imageUrl,
        })
        .eq('id', stallId)
        .select()
        .maybeSingle();

    if (row == null) {
      throw StateError('The assigned storefront could not be updated.');
    }

    final updatedStall = FoodStall.fromMap(row, menu: stall.menu);

    stall
      ..name = updatedStall.name
      ..description = updatedStall.description
      ..contactPhone = updatedStall.contactPhone
      ..contactEmail = updatedStall.contactEmail
      ..ordersPaused = updatedStall.ordersPaused
      ..opensAt = updatedStall.opensAt
      ..closesAt = updatedStall.closesAt
      ..pickupMinutes = updatedStall.pickupMinutes
      ..imageUrl = updatedStall.imageUrl;

    notifyListeners();
  }

  String _imageContentType(String fileName, Uint8List bytes) {
    final extension = fileName.split('.').last.toLowerCase();

    const contentTypes = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
    };

    final contentType = contentTypes[extension];

    if (contentType == null) {
      throw const FormatException('Choose a JPG, PNG, WebP, or GIF image.');
    }

    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const FormatException(
        'Image files must be between 1 byte and 5 MB.',
      );
    }

    return contentType;
  }

  Future<void> updateFood(String stallId, FoodItem updatedFood) async {
    final client = _requireClient();
    final stall = getStall(stallId);

    if (stall == null) {
      throw StateError('Food stall "$stallId" was not found.');
    }

    final row = await client
        .from('food_items')
        .update(updatedFood.toUpdateMap())
        .eq('id', updatedFood.id)
        .eq('stall_id', stallId)
        .select()
        .maybeSingle();

    if (row == null) {
      throw StateError('The menu item could not be updated.');
    }

    final index = stall.menu.indexWhere((item) => item.id == updatedFood.id);

    if (index == -1) {
      throw StateError('Menu item "${updatedFood.id}" was not found.');
    }

    stall.menu[index] = FoodItem.fromMap(row);
    notifyListeners();
  }

  Future<void> deleteFood(String stallId, String foodId) async {
    final client = _requireClient();
    final stall = getStall(stallId);

    if (stall == null) {
      throw StateError('Food stall "$stallId" was not found.');
    }

    await client
        .from('food_items')
        .delete()
        .eq('id', foodId)
        .eq('stall_id', stallId);

    stall.menu.removeWhere((item) => item.id == foodId);
    _favoriteIds.remove(foodId);

    notifyListeners();
  }

  Future<void> toggleAvailability(String stallId, String foodId) async {
    final client = _requireClient();
    final stall = getStall(stallId);
    final food = getFood(foodId);

    if (stall == null || food == null) {
      throw StateError('The menu item could not be found.');
    }

    final row = await client
        .from('food_items')
        .update({'is_available': !food.isAvailable})
        .eq('id', foodId)
        .eq('stall_id', stallId)
        .select()
        .maybeSingle();

    if (row == null) {
      throw StateError('The menu item availability could not be updated.');
    }

    final index = stall.menu.indexWhere((item) => item.id == foodId);

    stall.menu[index] = FoodItem.fromMap(row);
    notifyListeners();
  }

  // ============================================================
  // RECENT PRODUCTS / NOTIFICATIONS
  // Loads available food items added within the past 7 days.
  // Uses the existing food_items.created_at column.
  // ============================================================

  Future<List<Map<String, dynamic>>> loadRecentProducts({int days = 7}) async {
    final cutoff = DateTime.now()
        .subtract(Duration(days: days))
        .toUtc()
        .toIso8601String();

    final rows = await _requireClient()
        .from('food_items')
        .select('id, name, stall_id, created_at, food_stalls(name)')
        .eq('is_available', true)
        .gte('created_at', cutoff)
        .order('created_at', ascending: false)
        .limit(30)
        .timeout(_loadTimeout);

    if (rows.isEmpty) return rows;
    final readRows = await _requireClient()
        .from('product_notification_reads')
        .select('food_item_id')
        .inFilter('food_item_id', rows.map((row) => row['id']).toList())
        .timeout(_loadTimeout);
    final readIds = readRows.map((row) => row['food_item_id']).toSet();
    return [
      for (final row in rows) {...row, 'seen': readIds.contains(row['id'])},
    ];
  }

  Future<(FoodItem, FoodStall)> loadNotifiedProduct(String id) async {
    final generation = _loadGeneration;
    final row = await _requireClient()
        .from('food_items')
        .select('*, food_stalls(*)')
        .eq('id', id)
        .eq('is_available', true)
        .maybeSingle()
        .timeout(_loadTimeout);
    if (generation != _loadGeneration || row == null) {
      throw StateError('This product is no longer available.');
    }
    final food = FoodItem.fromMap(row);
    final stallRow = row['food_stalls'] as Map<String, dynamic>;
    final stall =
        getStall(stallRow['id'] as String) ??
        FoodStall.fromMap(stallRow, menu: []);
    if (getStall(stall.id) == null) _stalls.add(stall);
    final index = stall.menu.indexWhere((item) => item.id == id);
    if (index == -1) {
      stall.menu.add(food);
    } else {
      stall.menu[index] = food;
    }
    notifyListeners();
    return (food, stall);
  }

  Future<void> markProductSeen(String id) async {
    await _requireClient()
        .from('product_notification_reads')
        .upsert({'food_item_id': id}, ignoreDuplicates: true)
        .timeout(_loadTimeout);
  }

  Future<Map<String, dynamic>> loadDailySales(String stallId) async =>
      await _requireClient()
          .rpc<Map<String, dynamic>>(
            'get_daily_stall_sales',
            params: {'p_stall_id': stallId},
          )
          .timeout(_loadTimeout);

  Future<({int added, bool pricesChanged})> addOrderItemsToCart(
    PickupOrder order,
  ) async {
    final ids = order.items
        .map((item) => item['food_id'])
        .whereType<String>()
        .toSet();
    if (ids.isEmpty) return (added: 0, pricesChanged: false);
    final generation = _loadGeneration;
    final rows = await _requireClient()
        .from('food_items')
        .select('*, food_stalls(*)')
        .inFilter('id', ids.toList())
        .eq('is_available', true)
        .timeout(_loadTimeout);
    if (generation != _loadGeneration) return (added: 0, pricesChanged: false);

    final available = <String, FoodItem>{
      for (final row in rows)
        if (FoodStall.fromMap(
          row['food_stalls'] as Map<String, dynamic>,
          menu: [],
        ).acceptsOrders)
          row['id'] as String: FoodItem.fromMap(row),
    };
    var added = 0;
    var pricesChanged = false;
    for (final item in order.items) {
      final food = available[item['food_id']];
      if (food == null) continue;
      final type = item['type'] == 'meal'
          ? PurchaseType.meal
          : PurchaseType.solo;
      final quantity = item['quantity'] as int;
      final inCart = cart.items
          .where((line) => line.food.id == food.id && line.purchaseType == type)
          .fold<int>(0, (sum, line) => sum + line.quantity);
      final addQuantity = quantity.clamp(0, (99 - inCart).clamp(0, 99));
      if (addQuantity == 0) continue;
      final newPrice = type == PurchaseType.meal
          ? food.mealPrice
          : food.soloPrice;
      final oldSubtotal = item['subtotal'] as num;
      pricesChanged |=
          (newPrice * quantity * 100).round() != (oldSubtotal * 100).round();
      cart.addItem(food, type, addQuantity);
      added += addQuantity;
    }
    return (added: added, pricesChanged: pricesChanged);
  }

  Future<List<PickupOrder>> loadReadyOrders() async {
    if (_client == null) return [];
    final orders = await loadPickupOrders();
    return orders.where((order) => order.status == 'ready').toList();
  }

  Future<List<PickupOrder>> loadPickupOrders({String? stallId}) async {
    final rows = await _requireClient()
        .rpc<List<dynamic>>(
          'list_pickup_orders',
          params: {'p_stall_id': stallId},
        )
        .timeout(_loadTimeout);

    return rows.cast<Map<String, dynamic>>().map(PickupOrder.fromMap).toList();
  }

  Future<void> advancePickupOrder(String stallId, PickupOrder order) async {
    await _requireClient()
        .rpc<void>(
          'advance_pickup_order',
          params: {
            'p_order_id': order.id,
            'p_stall_id': stallId,
            'p_status': order.status,
          },
        )
        .timeout(_loadTimeout);
  }

  Future<PlacedOrder> placeOrder({
    required List<CartItem> items,
    required String paymentMethod,
  }) async {
    final client = _requireClient();
    _requireUser();

    final response = await client.rpc(
      'place_food_order',
      params: {
        'p_items': items
            .map(
              (item) => {
                'food_id': item.food.id,
                'purchase_type': item.purchaseType.name,
                'quantity': item.quantity,
              },
            )
            .toList(),
        'p_payment_method': paymentMethod,
      },
    );

    if (response is! Map) {
      throw const FormatException('Supabase returned an invalid order result.');
    }

    final total = response['total'];
    final itemCount = response['item_count'];
    final orderId = response['order_id'];

    if (total is! num || itemCount is! num || orderId is! String) {
      throw const FormatException('Supabase returned an incomplete order.');
    }

    for (final item in items) {
      final food = getFood(item.food.id);

      if (food != null) {
        food.orderCount += item.quantity;
      }
    }

    notifyListeners();

    return PlacedOrder(
      id: orderId,
      total: total.toDouble(),
      itemCount: itemCount.toInt(),
    );
  }

  SupabaseClient _requireClient() {
    final client = _client;

    if (client == null) {
      throw StateError('Supabase is not configured for this application.');
    }

    return client;
  }

  String _requireUser() {
    final userId = _userId;

    if (userId == null) {
      throw StateError('Sign in before saving account data.');
    }

    return userId;
  }

  @override
  void dispose() {
    cart.removeListener(notifyListeners);
    cart.dispose();
    super.dispose();
  }
}

class PendingStallAccount {
  const PendingStallAccount({
    required this.userId,
    required this.email,
    this.createdAt,
    this.needsReview = false,
    this.requestedName,
  });

  final DateTime? createdAt;
  final bool needsReview;
  final String? requestedName;
  final String userId;
  final String email;
}

class PlacedOrder {
  const PlacedOrder({
    required this.id,
    required this.total,
    required this.itemCount,
  });

  final String id;
  final double total;
  final int itemCount;
}
