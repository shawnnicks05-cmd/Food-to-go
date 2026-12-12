import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:food_to_go/account_type.dart';
import 'package:food_to_go/auth_screen.dart';
import 'package:food_to_go/main.dart';
import 'package:food_to_go/home_screen.dart';
import 'package:food_to_go/models/food_stall.dart';
import 'package:food_to_go/models/food_item.dart';
import 'package:food_to_go/models/pickup_order.dart';
import 'package:food_to_go/services/app_data.dart';
import 'package:food_to_go/services/theme_controller.dart';

class _LiveStallData extends AppData {
  _LiveStallData(FoodStall stall) : super.withStalls([stall]);

  VoidCallback? publishChange;
  void Function(bool)? setConnection;
  List<PickupOrder> orders = [];

  @override
  VoidCallback watchStallOrders(
    String stallId, {
    required VoidCallback onChange,
    required void Function(bool connected) onConnection,
  }) {
    expect(stallId, 'stall');
    publishChange = onChange;
    setConnection = onConnection;
    return () => publishChange = null;
  }

  @override
  Future<List<PickupOrder>> loadActiveOrders({String? stallId}) async => orders;
}

class _AdminTestData extends AppData {
  _AdminTestData() : super.withStalls([]);

  bool deletedAccount = false;

  @override
  Future<List<Map<String, dynamic>>> loadManagedAccounts(
    String search,
    int offset,
  ) async => deletedAccount
      ? []
      : [
          {
            'user_id': 'stall-user',
            'email': 'owner@example.com',
            'account_type': 'foodstall',
          },
        ];

  @override
  Future<void> deleteManagedAccount(String id) async {
    expect(id, 'stall-user');
    deletedAccount = true;
  }

  bool approved = false;
  bool renameBeforeApproval = false;
  String? requestedName = 'Campus Cafe';

  @override
  Future<List<FoodStall>> loadUnassignedStorefronts() async => [];

  @override
  Future<void> approveUnnamedStorefront(
    String userId, {
    String? newName,
    String? existingId,
  }) async {
    expect(userId, 'stall-user');
    expect(newName, 'Campus Noodles');
    expect(existingId, isNull);
    approved = true;
  }

  String? declineReason;

  bool deleted = false;
  final ticket = <String, dynamic>{
    'id': 'ticket-1',
    'kind': 'Concern',
    'subject': 'Missing pickup number',
    'description': 'Please check my receipt.',
    'status': 'New',
    'created_at': '2026-12-11T09:00:00Z',
    'archived_at': null,
  };

  @override
  Future<List<Map<String, dynamic>>> loadFeedback(String kind) async =>
      !deleted && kind == 'Concern' ? [ticket] : [];

  @override
  Future<void> updateFeedbackStatus(
    String id,
    String status,
    String previousStatus,
  ) async {
    expect(id, 'ticket-1');
    expect(ticket['status'], previousStatus);
    ticket['status'] = status;
  }

  @override
  Future<void> manageFeedbackTicket(String id, String action) async {
    expect(id, 'ticket-1');
    if (action == 'archive') {
      expect(ticket['status'], 'Resolved');
      ticket['archived_at'] = '2026-12-11T10:00:00Z';
    } else {
      expect(action, 'delete');
      expect(ticket['archived_at'], isNotNull);
      deleted = true;
    }
  }

  @override
  Future<List<PendingStallAccount>> loadPendingStallAccounts() async =>
      approved || declineReason != null
      ? []
      : [
          PendingStallAccount(
            userId: 'stall-user',
            email: 'owner@example.com',
            requestedName: requestedName,
          ),
        ];

  @override
  Future<Map<String, dynamic>> loadFavoriteDashboard() async => {
    'foods': [],
    'categories': [],
  };

  @override
  Future<void> declineStorefrontRequest(String userId, String reason) async {
    expect(userId, 'stall-user');
    declineReason = reason;
  }

  @override
  Future<void> approveRequestedStorefront(PendingStallAccount account) async {
    expect(account.userId, 'stall-user');
    expect(account.requestedName, requestedName);
    if (renameBeforeApproval) {
      renameBeforeApproval = false;
      requestedName = 'Campus Kitchen';
      throw const PostgrestException(
        code: 'P0001',
        message:
            'The applicant changed the stall name. Review the updated request.',
      );
    }
    approved = true;
  }
}

void main() {
  test('USJ-R email detection is case-insensitive and exact', () {
    expect(isUsjrEmail('student@usjr.edu.ph'), isTrue);
    expect(isUsjrEmail('STUDENT@USJR.EDU.PH'), isTrue);
    expect(isUsjrEmail('student@gmail.com'), isFalse);
    expect(isUsjrEmail('student@usjr.edu.ph.example.com'), isFalse);
  });

  testWidgets('Done submits login and stall signup from the last field', (
    tester,
  ) async {
    await tester.pumpWidget(const FoodToGoApp(supabaseConfigured: false));

    Future<void> enter(String label, String value) =>
        tester.enterText(find.widgetWithText(TextFormField, label), value);

    await enter('Email address', 'owner@gmail.com');
    await enter('Password', 'valid-password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final attempted = find.text(
      'Authentication is not configured for this application.',
    );
    expect(attempted, findsOneWidget);

    final create = find.text('New here? Create an account');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food stall'));
    await tester.pumpAndSettle();
    await enter('Stall name', 'Campus Cafe');
    await enter('Gmail address', 'owner@gmail.com');
    await enter('Password', 'valid-password');
    await enter('Confirm password', 'valid-password');
    expect(attempted, findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(attempted, findsOneWidget);
  });

  testWidgets('shows login and account creation options', (tester) async {
    await tester.pumpWidget(const FoodToGoApp(supabaseConfigured: false));

    expect(find.text('Welcome back'), findsOneWidget);
    expect(
      find.text('Sign in using your registered email address.'),
      findsOneWidget,
    );
    expect(find.text('Food stall'), findsNothing);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsOneWidget);

    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    expect(find.text('Student or faculty'), findsOneWidget);
    expect(find.text('Food stall'), findsOneWidget);
    expect(find.text('Use your USJ-R email.'), findsOneWidget);

    await tester.tap(find.text('Food stall'));
    await tester.pumpAndSettle();
    expect(find.text('Stall name'), findsOneWidget);
    expect(find.text('Gmail address'), findsOneWidget);

    expect(
      find.text('Use Gmail. Your stall needs admin approval.'),
      findsOneWidget,
    );
  });

  testWidgets('reset form keeps the email on a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const FoodToGoApp(supabaseConfigured: false));
    final email = find.widgetWithText(TextFormField, 'Email address');
    await tester.enterText(email, 'student@usjr.edu.ph');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset your password'), findsOneWidget);
    expect(find.text('student@usjr.edu.ph'), findsOneWidget);
    expect(find.text('Password'), findsNothing);
    await tester.tap(find.text('Back to log in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('student@usjr.edu.ph'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student navigation is visible at desktop width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final appData = AppData.withStalls([]);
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
    expect(find.byTooltip('Open navigation menu'), findsNothing);
    expect(find.text('Notifications'), findsOneWidget);
    await tester.tap(find.text('My Orders'));
    await tester.pumpAndSettle();
    expect(find.text('My Orders'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the app theme works across roles on a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() => ThemeController.setDarkMode(false));
    final appData = AppData.withStalls([
      FoodStall(
        id: 'stall',
        name: 'Campus Kitchen',
        imageUrl: '',
        description: '',
        menu: [],
      ),
    ]);
    addTearDown(appData.dispose);
    await tester.pumpWidget(const FoodToGoApp(supabaseConfigured: false));
    final auth = tester.element(find.byType(AuthScreen));
    final navigator = Navigator.of(auth);

    for (final (role, title) in [
      (AccountType.regular, 'Available Stalls'),
      (AccountType.foodStall, 'Welcome, Campus Kitchen'),
      (AccountType.admin, 'Admin workspace'),
    ]) {
      navigator.push<void>(
        MaterialPageRoute(
          builder: (_) => HomeScreen(
            accountType: role,
            email: 'test@example.com',
            storefrontId: role == AccountType.foodStall ? 'stall' : null,
            appData: appData,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final isDark in [false, true]) {
        ThemeController.setDarkMode(isDark);
        await tester.pumpAndSettle();
        final context = tester.element(find.text(title));
        expect(
          Theme.of(context).brightness,
          isDark ? Brightness.dark : Brightness.light,
        );
        expect(tester.takeException(), isNull);
      }
      ThemeController.setDarkMode(false);
      navigator.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('customer home and profile fit a narrow mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final appData = AppData.withStalls([]);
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
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.text('See all stalls'), findsOneWidget);
    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Reports & Concerns'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    final phone = find.widgetWithText(TextFormField, 'Phone number');
    await tester.enterText(phone, '+63 call 912-345-6789');
    expect(
      tester.widget<TextFormField>(phone).controller!.text,
      '+63  912-345-6789',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer home screen displays the signed-in account', (
    tester,
  ) async {
    final appData = AppData.withStalls([]);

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

    expect(find.text('Food to Go'), findsOneWidget);
    expect(find.text('Signed in as student@usjr.edu.ph'), findsOneWidget);
    expect(find.text('Best Sellers'), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsNothing);
    expect(find.byTooltip('Cart'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsNothing);
    expect(find.byTooltip('Favorites'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    for (final label in ['Home', 'Notifications']) {
      expect(
        find.descendant(of: find.byType(Drawer), matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.text('See all stalls'), findsOneWidget);
    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Reports & Concerns'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    expect(find.text('My Profile'), findsOneWidget);
    expect(find.text('Personal details'), findsOneWidget);
    expect(find.text('Save personal profile'), findsOneWidget);

    appData.dispose();
  });

  testWidgets('food stall account gets its assigned dashboard', (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appData = AppData.withStalls([
      FoodStall(
        id: 'waffle_time',
        name: 'Waffle Time',
        description: '',
        imageUrl: '',
        menu: [],
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'stall@example.com',
          accountType: AccountType.foodStall,
          storefrontId: 'waffle_time',
          appData: appData,
        ),
      ),
    );

    expect(find.text('Food Stall Dashboard'), findsOneWidget);
    expect(find.text('Welcome, Waffle Time'), findsOneWidget);
    expect(find.text('Manage Menu'), findsOneWidget);
    expect(find.byTooltip('My profile'), findsOneWidget);
    await tester.tap(find.byTooltip('My profile'));
    await tester.pumpAndSettle();
    expect(find.text('My Profile'), findsOneWidget);
    expect(find.text('Storefront details'), findsOneWidget);
    expect(find.text('Save storefront details'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('You can only manage the storefront assigned to your account.'),
      100,
    );
    expect(
      find.text('You can only manage the storefront assigned to your account.'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(find.text('Manage Menu'), 100);
    await tester.tap(find.text('Manage Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item'));
    await tester.pumpAndSettle();

    expect(find.text('Choose and upload image'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    appData.dispose();
  });

  testWidgets(
    'stall order counts react to live changes and poll on disconnect',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final data = _LiveStallData(
        FoodStall(
          id: 'stall',
          name: 'Campus Kitchen',
          description: '',
          imageUrl: '',
          menu: [],
        ),
      );
      addTearDown(data.dispose);
      PickupOrder order(String status) => PickupOrder.fromMap({
        'order_id': 'test-order',
        'stall_name': 'Campus Kitchen',
        'created_at': '2026-01-01T00:00:00Z',
        'payment_method': 'Cash on Pickup',
        'status': status,
        'items': <Map<String, dynamic>>[],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            email: 'stall@example.com',
            accountType: AccountType.foodStall,
            storefrontId: 'stall',
            appData: data,
          ),
        ),
      );
      data.setConnection!(true);
      await tester.pumpAndSettle();
      expect(find.text('New · 0'), findsOneWidget);
      data.orders = [order('placed')];
      data.publishChange!();
      await tester.pumpAndSettle();
      expect(find.text('New · 1'), findsOneWidget);
      data.orders = [order('preparing')];
      data.publishChange!();
      await tester.pumpAndSettle();
      expect(find.text('Preparing · 1'), findsOneWidget);
      data.setConnection!(false);
      data.orders = [order('ready')];
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('Reconnecting…'), findsOneWidget);
      expect(find.text('Ready · 1'), findsOneWidget);
    },
  );

  testWidgets('students can search and hide unavailable food', (tester) async {
    final appData = AppData.withStalls([
      FoodStall(
        id: 'cafe',
        name: 'Campus Cafe',
        description: '',
        imageUrl: '',
        menu: [
          FoodItem(
            id: 'rice',
            name: 'Rice Meal',
            description: '',
            imageUrl: '',
            soloPrice: 50,
            mealPrice: 65,
            category: 'Meals',
          ),
          FoodItem(
            id: 'cake',
            name: 'Rice Cake',
            description: '',
            imageUrl: '',
            soloPrice: 20,
            mealPrice: 30,
            category: 'Snacks',
            isAvailable: false,
          ),
        ],
      ),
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
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all stalls'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search food or stalls'),
      'rice',
    );
    await tester.pumpAndSettle();
    expect(find.text('Rice Meal'), findsOneWidget);
    expect(find.text('Rice Cake'), findsOneWidget);
    await tester.tap(find.text('Available now'));
    await tester.pumpAndSettle();
    expect(find.text('Rice Meal'), findsOneWidget);
    expect(find.text('Rice Cake'), findsNothing);
  });

  testWidgets('admin can decline a stall request with a reason', (
    tester,
  ) async {
    final appData = _AdminTestData();
    addTearDown(appData.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'admin@example.com',
          accountType: AccountType.admin,
          storefrontId: null,
          appData: appData,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.text('Approval Requests'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Decline request');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(
      find.byType(TextField),
      'Please use the name on your stall sign.',
    );
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(appData.declineReason, 'Please use the name on your stall sign.');
    expect(find.text('No requests need your attention.'), findsOneWidget);
  });

  testWidgets('admin reviews a renamed stall before approving it', (
    tester,
  ) async {
    final appData = _AdminTestData()..renameBeforeApproval = true;

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'admin@example.com',
          accountType: AccountType.admin,
          storefrontId: null,
          appData: appData,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Administrator Dashboard'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.text('Approval Requests'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Food Stall Account Approvals'), findsOneWidget);
    expect(find.text('Campus Cafe'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(appData.approved, isFalse);
    expect(find.text('Campus Kitchen'), findsOneWidget);
    expect(
      find.text(
        'The applicant changed the stall name. Review the updated request.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(appData.approved, isTrue);
    expect(find.text('No requests need your attention.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    appData.dispose();
  });
  testWidgets('admin must confirm before permanently deleting an account', (
    tester,
  ) async {
    final appData = _AdminTestData();
    addTearDown(appData.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'admin@example.com',
          accountType: AccountType.admin,
          storefrontId: null,
          appData: appData,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('User Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete account'));
    await tester.pumpAndSettle();
    expect(appData.deletedAccount, isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
    await tester.pumpAndSettle();
    expect(appData.deletedAccount, isTrue);
    expect(find.text('No matching accounts.'), findsOneWidget);
  });

  testWidgets('admin reviews, resolves, archives and deletes a concern', (
    tester,
  ) async {
    final appData = _AdminTestData();
    addTearDown(appData.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'admin@example.com',
          accountType: AccountType.admin,
          storefrontId: null,
          appData: appData,
        ),
      ),
    );
    Future<void> openSection(String name) async {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(Drawer), matching: find.text(name)),
      );
      await tester.pumpAndSettle();
    }

    await openSection('Concerns');
    expect(find.text('Missing pickup number'), findsOneWidget);
    for (final action in [
      'Mark reviewed',
      'Mark resolved',
      'Archive concern',
    ]) {
      await tester.ensureVisible(find.text(action));
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }
    expect(find.text('Missing pickup number'), findsNothing);
    await tester.tap(find.text('Archived'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete concern'));
    await tester.tap(find.text('Delete concern'));
    await tester.pumpAndSettle();
    expect(appData.deleted, isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete permanently'));
    await tester.pumpAndSettle();
    expect(appData.deleted, isTrue);
    expect(find.text('Missing pickup number'), findsNothing);
  });
  testWidgets('admin can approve an older application with no stall name', (
    tester,
  ) async {
    final appData = _AdminTestData()..requestedName = null;
    addTearDown(appData.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          email: 'admin@example.com',
          accountType: AccountType.admin,
          storefrontId: null,
          appData: appData,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.text('Approval Requests'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose storefront'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Campus Noodles');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm approval'));
    await tester.pumpAndSettle();
    expect(appData.approved, isTrue);
    expect(find.text('No requests need your attention.'), findsOneWidget);
  });
}
