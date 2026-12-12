import 'package:material_ui/material_ui.dart';

import '../services/app_data.dart';
import '../widgets/canteen_ui.dart';

class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key, required this.appData});

  final AppData appData;

  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  final _search = TextEditingController();
  String _query = '';
  int _offset = 0;
  bool _deleting = false;
  late Future<List<Map<String, dynamic>>> _accounts = widget.appData
      .loadManagedAccounts(_query, _offset);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load(int offset) => setState(() {
    _offset = offset;
    _accounts = widget.appData.loadManagedAccounts(_query, offset);
  });

  void _submitSearch() {
    _query = _search.text.trim();
    _load(0);
  }

  Future<void> _delete(String id, String email) async {
    if (_deleting) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permanently delete account?'),
        content: Text(
          'This removes $email and their account-linked orders and reports. '
          'Uploaded files stay in storage. Account deletion cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep account'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true || _deleting) return;
    setState(() => _deleting = true);
    try {
      await widget.appData.deleteManagedAccount(id);
      if (mounted) _load(_offset);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete this account.')),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('User Accounts')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _submitSearch(),
            decoration: InputDecoration(
              labelText: 'Search by email',
              suffixIcon: IconButton(
                tooltip: 'Search accounts',
                onPressed: _submitSearch,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder(
            future: _accounts,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final accounts = snapshot.data;
              if (accounts == null) {
                return PageNotice(
                  icon: Icons.people_outline,
                  message: 'Could not load accounts.',
                  onRetry: () => _load(_offset),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  if (accounts.isEmpty) const Text('No matching accounts.'),
                  for (final account in accounts)
                    Card(
                      child: ListTile(
                        title: Text(account['email'] as String),
                        subtitle: Text(switch (account['account_type']) {
                          'admin' => 'Administrator',
                          'foodstall' => 'Food stall',
                          _ => 'Student or faculty',
                        }),
                        trailing: IconButton(
                          tooltip: 'Delete account',
                          onPressed:
                              _deleting ||
                                  widget.appData.isSignedInAccount(
                                    account['user_id'] as String,
                                  )
                              ? null
                              : () => _delete(
                                  account['user_id'] as String,
                                  account['email'] as String,
                                ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (_offset > 0)
                        TextButton(
                          onPressed: () => _load(_offset - 50),
                          child: const Text('Previous'),
                        ),
                      if (accounts.length == 50)
                        TextButton(
                          onPressed: () => _load(_offset + 50),
                          child: const Text('Next'),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
