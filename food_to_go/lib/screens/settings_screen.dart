import 'package:material_ui/material_ui.dart';

import '../services/app_data.dart';
import '../models/food_stall.dart';
import '../services/theme_controller.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.email,
    required this.onSignOut,
    required this.appData,
    required this.profileMetadata,
    this.stall,
  });

  final String email;
  final VoidCallback onSignOut;
  final AppData appData;
  final dynamic profileMetadata;
  final FoodStall? stall;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // My Profile
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('My Profile'),
              subtitle: const Text('View your account information.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfileScreen(
                      appData: appData,
                      profileMetadata: profileMetadata,
                      email: email,
                      stall: stall,
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // Change Appearance
          Card(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeController.mode,
              builder: (context, mode, _) {
                final isDark = mode == ThemeMode.dark;

                return SwitchListTile(
                  secondary: Icon(isDark ? Icons.dark_mode : Icons.light_mode),
                  title: const Text('Change appearance'),
                  subtitle: Text(isDark ? 'Dark Mode' : 'Light Mode'),
                  value: isDark,
                  onChanged: ThemeController.setDarkMode,
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // FAQ
          Card(
            child: ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Frequently Asked Questions'),
              subtitle: const Text('Find answers about Food to Go.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FAQScreen()),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // Logout
          Card(
            child: ListTile(
              leading: Icon(
                Icons.logout,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                'Log out',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              subtitle: const Text('Sign out of your account.'),
              onTap: () => _confirmLogout(context),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log out?'),
          content: const Text(
            'Are you sure you want to log out of Food to Go?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                onSignOut();
              },
              child: const Text('Log out'),
            ),
          ],
        );
      },
    );
  }
}

class FAQScreen extends StatelessWidget {
  const FAQScreen({super.key});

  static const List<Map<String, String>> questions = [
    {
      'question': 'How do I order food?',
      'answer':
          'Select a food stall, browse its menu, choose your food, '
          'add it to your cart, and proceed to checkout.',
    },
    {
      'question': 'How do I add food to Favorites?',
      'answer': 'Open a food item and tap the favorite icon to save it.',
    },
    {
      'question': 'Can I edit my cart?',
      'answer':
          'Yes. You can change the quantity or remove food items '
          'before placing your order.',
    },
    {
      'question': 'How can I contact a food stall?',
      'answer':
          'Open Reports & Concerns and use the Call Stall Staff '
          'section to contact an available stall.',
    },
    {
      'question': 'How do I change the appearance?',
      'answer':
          'Go to Settings and use the Change Appearance switch '
          'to enable Light Mode or Dark Mode.',
    },
    {
      'question': 'Can I cancel or change an order?',
      'answer':
          'Once an order is submitted, contact the food stall '
          'directly for assistance.',
    },
    {
      'question': 'Does Food to Go support GCash?',
      'answer':
          'GCash is planned for a future update. It is not '
          'currently available as a payment option.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Frequently Asked Questions')),
      body: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: questions.length,
        itemBuilder: (context, index) {
          final item = questions[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ExpansionTile(
              leading: const Icon(Icons.help_outline),
              title: Text(
                item['question']!,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(item['answer']!),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
