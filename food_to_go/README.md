# Food to Go

Food to Go is a campus pickup-ordering application for the University of San Jose-Recoletos (USJ-R), built using **Flutter** and **Supabase**. It helps students order food from campus stalls without having to wait in long lines.

## How It Works

- **Regular Users (Customers)** sign up using a USJ-R email address, browse available food stalls, view menus, add items to their cart, place pickup orders, and save favorite food items.
- **Food Stall Owners** request an account and wait for an administrator to approve their request and assign a storefront. Once approved, they can manage their menu, update food prices and availability, and process incoming orders.
- **Administrators** manage Food Stall account requests, approve or reject applications, and assign available storefronts.

An order can include food from several stalls. Each stall only manages the items assigned to its storefront. Orders follow this process:

**Order placed → Preparing → Ready for pickup → Picked up**

The customer can monitor order progress through **My Orders**. The orders screen checks for updates every 15 seconds while open and also provides a manual refresh option. Customers pay at the stall when collecting their orders.

## Main Features

### Regular User Features

- **Account Registration and Login** – Regular Users register using their USJ-R email address.
- **Food Stall Browsing** – View available campus food stalls and their menus.
- **Food Cart** – Add food items, change quantities, and review the items before checkout.
- **Pickup Ordering** – Submit an order and receive an order number.
- **My Orders** – Track the status of submitted orders.
- **Favorites** – Save favorite food items for easier access.
- **Notifications** – View recently added food products.
- **Settings** – Access application settings, frequently asked questions (FAQ), and appearance preferences.
- **Dark and Light Mode** – Change the application's appearance through the settings screen.
- **Reports and Concerns** – Access the report form and the option to contact stall staff.

### Food Stall Owner Features

- **Account Approval** – Food Stall accounts must be approved by an administrator before accessing their assigned storefront.
- **Menu Management** – Add and manage food items for the assigned storefront.
- **Food Item Updates** – Update food names, descriptions, prices, and images.
- **Availability Management** – Change whether a food item is available for ordering.
- **Stall Orders** – View incoming orders and update their progress.
- **Order Status Management** – Move orders through the available preparation and pickup statuses.

### Administrator Features

- **Food Stall Account Approval** – Review applications and approve or reject Food Stall accounts.
- **Storefront Assignment** – Assign available storefronts to approved Food Stall accounts.
- **Admin Dashboard** – Access the administrator's main dashboard.
- **Reports and Concerns Sections** – Access the dashboard sections prepared for reviewing customer reports and concerns.

Some administrator dashboard statistics and report-management functions still require additional backend support. They should not be considered fully operational until their database queries and submission workflows are connected.

## Application Appearance and Additional Functions

The application includes a settings screen where users can change between dark and light mode, view frequently asked questions, and sign out.

The notifications screen displays recently added food products. It currently works as an in-app recent-products list and does not represent push notifications.

The Reports and Concerns screen provides a form interface for customers and a contact option for stall staff. Actual report submission and administrator review require a connected backend workflow.

GCash is considered a possible future payment option. The current ordering process uses payment at pickup; GCash is not an active payment method.

## Start Here in the Code

| File | What It Does |
|---|---|
| `lib/auth_screen.dart` | Handles user registration, login, and authentication. |
| `lib/home_screen.dart` | Displays the dashboard based on the signed-in account type. |
| `lib/screens/checkout_screen.dart` | Sends the cart to Supabase and displays the order number. |
| `lib/screens/orders_screen.dart` | Displays order status to customers and order actions to stall owners. |
| `lib/screens/favorites_screens.dart` | Displays the user's saved favorite food items. |
| `lib/screens/settings_screen.dart` | Contains appearance settings, FAQ access, and logout. |
| `lib/screens/notifications_screen.dart` | Displays recently added food products. |
| `lib/screens/reports_concerns_screen.dart` | Provides the Reports and Concerns interface and stall contact option. |
| `lib/screens/admin_dashboard_screen.dart` | Displays administrator dashboard sections and Food Stall approval requests. |
| `lib/screens/owner_menu_screen.dart` | Allows Food Stall owners to manage their menu. |
| `lib/models/pickup_order.dart` | Converts database responses into a Dart order model. |
| `lib/services/app_data.dart` | Reads and writes application data through Supabase, including menu, favorites, and order operations. |
| `lib/services/theme_controller.dart` | Controls the application's dark and light theme. |
| `supabase/01_base_schema.sql` | Creates the database tables, access policies, and order-related database functions. |

## Order Status Process

When a Food Stall owner taps the button to advance an order, the application calls the order update method in `AppData`.

The process works as follows:

1. The owner opens the **Stall Orders** screen.
2. The owner selects an order and advances its status.
3. The application sends the order ID and current status to Supabase.
4. Supabase checks the storefront ownership and updates the order status.
5. The customer can see the updated status through **My Orders**.

This keeps the order information synchronized between the customer and the assigned Food Stall.

## Database and Authentication

Food to Go uses **Supabase** for authentication and database operations.

The database stores information such as:

- User accounts and account types
- Food stalls and storefront assignments
- Food items and their availability
- Customer favorites
- Pickup orders and their statuses

Access to application data is controlled through Supabase authentication and database access policies. Regular Users and Food Stall accounts have different permissions depending on their account type.

## Setup and Testing

Follow the [Supabase Setup Guide](supabase/README.md) to apply the database schema, configure the project, create an administrator account, and prepare the application for deployment.

Make sure the required Supabase configuration is available before running the application.

Run the following commands from the project directory:

```powershell
flutter pub get
flutter run -d chrome
flutter test
```

To check for code issues, run:

```powershell
flutter analyze
```

## Future Improvements

Possible improvements for future versions include:

- GCash or other online payment integration.
- Push notifications for order updates and newly added products.
- A fully connected Reports and Concerns submission and administrator review system.
- Administrator dashboard statistics for popular food items and customer activity.
- Favorite food category statistics for each storefront.
- Improved reporting and analytics for Food Stall owners and administrators.

## Project Purpose

Food to Go aims to make campus food ordering more convenient for USJ-R students and staff. By allowing customers to browse menus and place pickup orders through the application, it helps reduce waiting time and makes the ordering process more organized for both customers and Food Stall owners.