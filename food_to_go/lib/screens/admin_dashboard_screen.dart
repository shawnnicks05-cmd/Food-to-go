
import 'package:flutter/material.dart';

import '../services/app_data.dart';

enum AdminSection {
  dashboard,
  reports,
  concerns,
  approvalRequests,
  topFavoriteFoods,
  favoriteCategoryPerStall,
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.appData,
    required this.onSignOut,
  });

  final AppData appData;
  final VoidCallback onSignOut;

  @override
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState
    extends State<AdminDashboardScreen> {
  AdminSection _section = AdminSection.dashboard;

  List<PendingStallAccount> _accounts = [];

  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _concerns = [];

  Map<String, dynamic> _favoriteDashboard = {};

  bool _loading = false;
  bool _processing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCurrentSection();
  }

  // ============================================================
  // DATA LOADING
  // ============================================================

  Future<void> _loadCurrentSection() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      switch (_section) {
        case AdminSection.dashboard:
          break;

        case AdminSection.approvalRequests:
          _accounts =
              await widget.appData.loadPendingStallAccounts();
          break;

        case AdminSection.reports:
          _reports =
              await widget.appData.loadFeedback('Report');
          break;

        case AdminSection.concerns:
          _concerns =
              await widget.appData.loadFeedback('Concern');
          break;

        case AdminSection.topFavoriteFoods:
        case AdminSection.favoriteCategoryPerStall:
          _favoriteDashboard =
              await widget.appData.loadFavoriteDashboard();
          break;
      }
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ============================================================
  // APPROVE STOREFRONT REQUEST
  // ============================================================

  Future<void> _approve(
    PendingStallAccount account,
  ) async {
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      await widget.appData.approveRequestedStorefront(account);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${account.email} has been approved.',
          ),
        ),
      );

      await _loadCurrentSection();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Unable to approve account: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // ============================================================
  // DECLINE STOREFRONT REQUEST
  // ============================================================

  Future<void> _decline(
    PendingStallAccount account,
  ) async {
    final controller = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Decline Application'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Decline the storefront request from '
                '${account.email}?',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason for declining',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().isEmpty) {
                  return;
                }

                Navigator.pop(
                  dialogContext,
                  controller.text.trim(),
                );
              },
              child: const Text('Decline'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (reason == null || reason.isEmpty) return;

    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      await widget.appData.declineStorefrontRequest(
        account.userId,
        reason,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${account.email} application declined.',
          ),
        ),
      );

      await _loadCurrentSection();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Unable to decline application: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // ============================================================
  // FEEDBACK STATUS
  // ============================================================

  Future<void> _updateFeedback(
    String id,
    String status,
  ) async {
    try {
      await widget.appData.updateFeedbackStatus(
        id,
        status,
      );

      await _loadCurrentSection();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Feedback status updated.'),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Unable to update feedback: $error';
        });
      }
    }
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  String get _title {
    switch (_section) {
      case AdminSection.dashboard:
        return 'Administrator Dashboard';

      case AdminSection.reports:
        return 'Reports';

      case AdminSection.concerns:
        return 'Concerns';

      case AdminSection.approvalRequests:
        return 'Approval Requests';

      case AdminSection.topFavoriteFoods:
        return 'Top 3 Favorite Foods';

      case AdminSection.favoriteCategoryPerStall:
        return 'Favorite Category per Stall';
    }
  }

  void _selectSection(AdminSection section) {
    setState(() {
      _section = section;
    });

    Navigator.pop(context);

    _loadCurrentSection();
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _processing
                ? null
                : _loadCurrentSection,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                color: Theme.of(context)
                    .colorScheme
                    .primaryContainer,
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      child: Icon(
                        Icons.admin_panel_settings,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Food to Go',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge,
                    ),
                    const Text('Administrator'),
                  ],
                ),
              ),

              _drawerItem(
                icon: Icons.dashboard_outlined,
                title: 'Dashboard',
                section: AdminSection.dashboard,
              ),

              _drawerItem(
                icon: Icons.flag_outlined,
                title: 'Reports',
                section: AdminSection.reports,
              ),

              _drawerItem(
                icon: Icons.message_outlined,
                title: 'Concerns',
                section: AdminSection.concerns,
              ),

              _drawerItem(
                icon: Icons.fact_check_outlined,
                title: 'Approval Requests',
                section: AdminSection.approvalRequests,
              ),

              const Divider(),

              Padding(
                padding: const EdgeInsets.fromLTRB(
                  16, 8, 16, 4,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ANALYTICS',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall,
                  ),
                ),
              ),

              _drawerItem(
                icon: Icons.leaderboard_outlined,
                title: 'Top 3 Favorite Foods',
                section: AdminSection.topFavoriteFoods,
              ),

              _drawerItem(
                icon: Icons.category_outlined,
                title: 'Favorite Category per Stall',
                section: AdminSection.favoriteCategoryPerStall,
              ),

              const Spacer(),

              const Divider(),

              ListTile(
                leading: const Icon(
                  Icons.logout,
                  color: Colors.red,
                ),
                title: const Text('Log out'),
                onTap: widget.onSignOut,
              ),
            ],
          ),
        ),
      ),

      body: _buildSelectedPage(),
    );
  }

  // ============================================================
  // DRAWER ITEM
  // ============================================================

  Widget _drawerItem({
    required IconData icon,
    required String title,
    required AdminSection section,
  }) {
    return ListTile(
      selected: _section == section,
      leading: Icon(icon),
      title: Text(title),
      onTap: () => _selectSection(section),
    );
  }

  // ============================================================
  // PAGE SELECTION
  // ============================================================

  Widget _buildSelectedPage() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 45,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadCurrentSection,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    switch (_section) {
      case AdminSection.dashboard:
        return _buildDashboard();

      case AdminSection.reports:
        return _buildFeedbackPage(
          'Submitted Reports',
          _reports,
        );

      case AdminSection.concerns:
        return _buildFeedbackPage(
          'Submitted Concerns',
          _concerns,
        );

      case AdminSection.approvalRequests:
        return _buildApprovalRequests();

      case AdminSection.topFavoriteFoods:
        return _buildTopFavoriteFoods();

      case AdminSection.favoriteCategoryPerStall:
        return _buildFavoriteCategories();
    }
  }

  // ============================================================
  // ADMIN DASHBOARD
  // ============================================================

  Widget _buildDashboard() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Welcome, Administrator!',
          style: Theme.of(context)
              .textTheme
              .headlineSmall,
        ),

        const SizedBox(height: 6),

        const Text(
          'Manage Food to Go and monitor its activities.',
        ),

        const SizedBox(height: 22),

        Card(
          child: ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('Regular Users'),
            subtitle: const Text(
              'Account activity is not currently aggregated.',
            ),
          ),
        ),

        Card(
          child: ListTile(
            leading: const Icon(Icons.store_outlined),
            title: const Text('Food Stall / Staff'),
            subtitle: const Text(
              'Account activity is not currently aggregated.',
            ),
          ),
        ),

        const SizedBox(height: 20),

        FilledButton.icon(
          onPressed: () {
            setState(() {
              _section = AdminSection.approvalRequests;
            });

            _loadCurrentSection();
          },
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Manage Approval Requests'),
        ),
      ],
    );
  }

  // ============================================================
  // APPROVAL REQUESTS
  // ============================================================

  Widget _buildApprovalRequests() {
    return RefreshIndicator(
      onRefresh: _loadCurrentSection,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Food Stall Applications',
            style: Theme.of(context).textTheme.titleLarge,
          ),

          const SizedBox(height: 8),

          const Text(
            'Review the storefront names requested by '
            'Food Stall applicants.',
          ),

          const SizedBox(height: 16),

          if (_accounts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  'There are no pending applications.',
                ),
              ),
            ),

          ..._accounts.map(
            (account) => Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      account.email,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium,
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Requested storefront name:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      account.requestedName ??
                          'No storefront name provided',
                    ),

                    const SizedBox(height: 8),

                    if (account.createdAt != null)
                      Text(
                        'Submitted: ${account.createdAt}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),

                    if (account.needsReview)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'This application needs review.',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                    const SizedBox(height: 14),

                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _processing
                                ? null
                                : () => _approve(account),
                            child: const Text('Approve'),
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: OutlinedButton(
                            onPressed: _processing
                                ? null
                                : () => _decline(account),
                            child: const Text('Decline'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REPORTS AND CONCERNS
  // ============================================================

  Widget _buildFeedbackPage(
    String title,
    List<Map<String, dynamic>> feedback,
  ) {
    return RefreshIndicator(
      onRefresh: _loadCurrentSection,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
          ),

          const SizedBox(height: 12),

          if (feedback.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text('No submissions found.'),
              ),
            ),

          ...feedback.map((item) {
            final id = item['id'] as String;
            final subject = item['subject'] as String? ??
                'No subject';

            final description =
                item['description'] as String? ?? '';

            final status =
                item['status'] as String? ?? 'Pending';

            final createdAt =
                item['created_at'] as String? ?? '';

            final stallData = item['food_stalls'];

            String stallName = 'General';

            if (stallData is Map) {
              stallName =
                  stallData['name']?.toString() ?? 'General';
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium,
                    ),

                    const SizedBox(height: 8),

                    Text(description),

                    const SizedBox(height: 12),

                    Text('Storefront: $stallName'),

                    Text('Status: $status'),

                    if (createdAt.isNotEmpty)
                      Text(
                        'Submitted: $createdAt',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      initialValue: [
                        'Pending',
                        'In Progress',
                        'Resolved',
                        'Closed',
                      ].contains(status)
                          ? status
                          : 'Pending',
                      decoration: const InputDecoration(
                        labelText: 'Update status',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Pending',
                          child: Text('Pending'),
                        ),
                        DropdownMenuItem(
                          value: 'In Progress',
                          child: Text('In Progress'),
                        ),
                        DropdownMenuItem(
                          value: 'Resolved',
                          child: Text('Resolved'),
                        ),
                        DropdownMenuItem(
                          value: 'Closed',
                          child: Text('Closed'),
                        ),
                      ],
                      onChanged: _processing
                          ? null
                          : (value) {
                              if (value != null &&
                                  value != status) {
                                _updateFeedback(id, value);
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ============================================================
  // TOP 3 FAVORITE FOODS
  // ============================================================

  Widget _buildTopFavoriteFoods() {
    final foods = _favoriteDashboard['foods'];

    final foodList = foods is List ? foods : [];

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Top 3 Favorite Foods',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 8),

        const Text(
          'The most frequently favorited food items '
          'across users.',
        ),

        const SizedBox(height: 16),

        if (foodList.isEmpty)
          const Text('No favorite food statistics available.'),

        ...foodList.asMap().entries.map((entry) {
          final index = entry.key;
          final food = Map<String, dynamic>.from(
            entry.value as Map,
          );

          return Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text('${index + 1}'),
              ),
              title: Text(
                food['food_name']?.toString() ??
                    'Unknown food',
              ),
              subtitle: Text(
                food['stall_name']?.toString() ??
                    'Unknown stall',
              ),
              trailing: Text(
                '${food['saves'] ?? 0} saves',
              ),
            ),
          );
        }),
      ],
    );
  }

  // ============================================================
  // FAVORITE CATEGORY PER STALL
  // ============================================================

  Widget _buildFavoriteCategories() {
    final categories = _favoriteDashboard['categories'];

    final categoryList =
        categories is List ? categories : [];

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Favorite Category per Stall',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 8),

        const Text(
          'The most popular food category for each storefront.',
        ),

        const SizedBox(height: 16),

        if (categoryList.isEmpty)
          const Text(
            'No favorite category statistics available.',
          ),

        ...categoryList.map((entry) {
          final category = Map<String, dynamic>.from(
            entry as Map,
          );

          return Card(
            child: ListTile(
              leading: const Icon(
                Icons.category_outlined,
              ),
              title: Text(
                category['stall_name']?.toString() ??
                    'Unknown stall',
              ),
              subtitle: Text(
                category['category']?.toString() ??
                    'Uncategorized',
              ),
              trailing: Text(
                '${category['saves'] ?? 0} saves',
              ),
            ),
          );
        }),
      ],
    );
  }
}
