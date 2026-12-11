import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';
import '../widgets/role_scaffold.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/app_data.dart';
import '../models/food_stall.dart';

enum AdminSection {
  dashboard,
  reports,
  concerns,
  archivedTickets,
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
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  AdminSection _section = AdminSection.dashboard;

  List<PendingStallAccount> _accounts = [];

  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _concerns = [];
  List<Map<String, dynamic>> _archivedTickets = [];
  String _ticketSort = 'Newest first';

  Map<String, dynamic> _favoriteDashboard = {};

  bool _loading = false;
  bool _processing = false;
  String? _error;
  int _loadId = 0;
  int? _pendingCount;

  @override
  void initState() {
    super.initState();
    _loadCurrentSection();
  }

  // ============================================================
  // DATA LOADING
  // ============================================================

  Future<void> _loadCurrentSection() async {
    final loadId = ++_loadId;
    bool isCurrent() => mounted && _loadId == loadId;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      switch (_section) {
        case AdminSection.dashboard:
          // A dashboard refresh should still work if approvals are unavailable.
          try {
            final accounts = await widget.appData.loadPendingStallAccounts();
            if (isCurrent()) _pendingCount = accounts.length;
          } catch (_) {}
          break;

        case AdminSection.approvalRequests:
          final accounts = await widget.appData.loadPendingStallAccounts();
          if (isCurrent()) {
            _accounts = accounts;
            _pendingCount = accounts.length;
          }
          break;

        case AdminSection.reports:
          final reports = await widget.appData.loadFeedback('Report');
          if (isCurrent()) _reports = reports;
          break;

        case AdminSection.concerns:
          final concerns = await widget.appData.loadFeedback('Concern');
          if (isCurrent()) _concerns = concerns;
          break;

        case AdminSection.archivedTickets:
          final tickets = await widget.appData.loadArchivedFeedback();
          if (isCurrent()) _archivedTickets = tickets;
          break;

        case AdminSection.topFavoriteFoods:
        case AdminSection.favoriteCategoryPerStall:
          final metrics = await widget.appData.loadFavoriteDashboard();
          if (isCurrent()) _favoriteDashboard = metrics;
          break;
      }
    } catch (error) {
      if (isCurrent()) _error = error.toString();
    } finally {
      if (isCurrent()) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ============================================================
  // APPROVE STOREFRONT REQUEST
  // ============================================================

  String _approvalMessage(Object error, String fallback) {
    if (error is! PostgrestException) return fallback;
    if (error.code == 'PGRST202') {
      return 'Apply the latest Food to Go SQL upgrade, then refresh the requests.';
    }
    if (error.code == 'P0001') return error.message;
    return fallback;
  }

  void _showApprovalMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _approve(PendingStallAccount account) async {
    if (_processing) return;
    final needsName = account.requestedName?.trim().isEmpty ?? true;
    final assignment = needsName ? await _chooseStorefront(account) : null;
    if (!mounted || _processing || (needsName && assignment == null)) return;
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      if (assignment == null) {
        await widget.appData.approveRequestedStorefront(account);
      } else {
        final requests = await widget.appData.loadPendingStallAccounts();
        final current = requests
            .where((request) => request.userId == account.userId)
            .firstOrNull;
        if (current == null ||
            (current.requestedName?.trim().isNotEmpty ?? false)) {
          await _loadCurrentSection();
          if (mounted) {
            _showApprovalMessage(
              'The request changed. Review the updated list.',
            );
          }
          return;
        }
        await widget.appData.approveUnnamedStorefront(
          account.userId,
          newName: assignment.name,
          existingId: assignment.id,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${account.email} has been approved.')),
      );

      await _loadCurrentSection();
    } catch (error) {
      if (!mounted) return;
      await _loadCurrentSection();
      if (mounted) {
        _showApprovalMessage(
          _approvalMessage(error, 'Could not approve the request. Try again.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  Future<({String? name, String? id})?> _chooseStorefront(
    PendingStallAccount account,
  ) {
    final storefronts = widget.appData.loadUnassignedStorefronts();
    String? existingId;
    var name = '';
    return showDialog<({String? name, String? id})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          scrollable: true,
          title: const Text('Choose a storefront'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(account.email),
              FutureBuilder<List<FoodStall>>(
                future: storefronts,
                builder: (context, snapshot) {
                  final stalls = snapshot.data ?? [];
                  if (stalls.isEmpty) return const SizedBox.shrink();
                  return DropdownButtonFormField<String>(
                    initialValue: existingId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Unassigned storefront',
                    ),
                    items: [
                      const DropdownMenuItem(
                        child: Text('Create a new storefront'),
                      ),
                      for (final stall in stalls)
                        DropdownMenuItem(
                          value: stall.id,
                          child: Text(stall.name),
                        ),
                    ],
                    onChanged: (value) => refresh(() => existingId = value),
                  );
                },
              ),
              if (existingId == null)
                TextField(
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'New storefront name',
                  ),
                  onChanged: (value) => refresh(() => name = value.trim()),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: existingId == null && name.isEmpty
                  ? null
                  : () => Navigator.pop(context, (
                      name: existingId == null ? name : null,
                      id: existingId,
                    )),
              child: const Text('Confirm approval'),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // DECLINE STOREFRONT REQUEST
  // ============================================================

  Future<void> _decline(PendingStallAccount account) async {
    if (_processing) return;
    var input = '';

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          scrollable: true,
          title: const Text('Decline application'),
          content: TextField(
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for declining',
            ),
            onChanged: (value) => refresh(() => input = value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: input.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, input),
              child: const Text('Decline request'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || reason == null || reason.isEmpty) return;

    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      await widget.appData.declineStorefrontRequest(account.userId, reason);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${account.email} application declined.')),
      );

      await _loadCurrentSection();
    } catch (error) {
      if (!mounted) return;
      await _loadCurrentSection();
      if (mounted) {
        _showApprovalMessage(
          _approvalMessage(error, 'Could not decline the request. Try again.'),
        );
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

  Future<void> _updateFeedback(String id, String status) async {
    try {
      await widget.appData.updateFeedbackStatus(id, status);

      await _loadCurrentSection();

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Feedback status updated.')));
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

      case AdminSection.archivedTickets:
        return 'Archived Tickets';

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

    _loadCurrentSection();
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return RoleScaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _processing ? null : _loadCurrentSection,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      navigation: (context, close) => SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 28,
                    child: Icon(Icons.admin_panel_settings),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Food to Go',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Text('Administrator'),
                ],
              ),
            ),

            _drawerItem(
              close: close,
              icon: Icons.dashboard_outlined,
              title: 'Dashboard',
              section: AdminSection.dashboard,
            ),

            _drawerItem(
              close: close,
              icon: Icons.flag_outlined,
              title: 'Reports',
              section: AdminSection.reports,
            ),

            _drawerItem(
              close: close,
              icon: Icons.message_outlined,
              title: 'Concerns',
              section: AdminSection.concerns,
            ),

            _drawerItem(
              close: close,
              icon: Icons.archive_outlined,
              title: 'Archived Tickets',
              section: AdminSection.archivedTickets,
            ),

            _drawerItem(
              close: close,
              icon: Icons.fact_check_outlined,
              title: 'Approval Requests',
              section: AdminSection.approvalRequests,
            ),

            const Divider(),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'ANALYTICS',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),

            _drawerItem(
              close: close,
              icon: Icons.leaderboard_outlined,
              title: 'Top 3 Favorite Foods',
              section: AdminSection.topFavoriteFoods,
            ),

            _drawerItem(
              close: close,
              icon: Icons.category_outlined,
              title: 'Favorite Category per Stall',
              section: AdminSection.favoriteCategoryPerStall,
            ),

            const Divider(),

            ListTile(
              leading: Icon(
                Icons.logout,
                color: Theme.of(context).colorScheme.error,
              ),
              title: const Text('Log out'),
              onTap: widget.onSignOut,
            ),
          ],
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
    required VoidCallback close,
  }) {
    return ListTile(
      selected: _section == section,
      leading: Icon(icon),
      title: Text(title),
      trailing:
          section == AdminSection.approvalRequests && (_pendingCount ?? 0) > 0
          ? StatusLabel('$_pendingCount')
          : null,
      onTap: () {
        close();
        _selectSection(section);
      },
    );
  }

  // ============================================================
  // PAGE SELECTION
  // ============================================================

  Widget _buildSelectedPage() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 45),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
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
        return _buildFeedbackPage('Submitted Reports', _reports);

      case AdminSection.concerns:
        return _buildFeedbackPage('Submitted Concerns', _concerns);

      case AdminSection.approvalRequests:
        return _buildApprovalRequests();

      case AdminSection.archivedTickets:
        return _buildFeedbackPage(
          'Archived Tickets',
          _archivedTickets,
          archived: true,
        );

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
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Admin workspace', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        for (final (section, label, icon) in [
          (
            AdminSection.approvalRequests,
            'Approval Requests',
            Icons.fact_check_outlined,
          ),
          (AdminSection.reports, 'Reports', Icons.flag_outlined),
          (AdminSection.concerns, 'Concerns', Icons.message_outlined),
          (
            AdminSection.archivedTickets,
            'Archived Tickets',
            Icons.archive_outlined,
          ),
        ])
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                child: Icon(icon),
              ),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                setState(() => _section = section);
                _loadCurrentSection();
              },
            ),
          ),
      ],
    );
  }

  Widget _buildApprovalRequests() {
    return RefreshIndicator(
      onRefresh: _loadCurrentSection,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Food Stall Account Approvals',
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
              child: Center(child: Text('No requests need your attention.')),
            ),

          ..._accounts.map(
            (account) => Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      account.email,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Requested storefront name:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      account.requestedName ??
                          'No name submitted. Choose a storefront to approve.',
                    ),

                    const SizedBox(height: 8),

                    if (account.createdAt != null)
                      Text(
                        'Submitted: ${account.createdAt}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),

                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusLabel(
                        account.needsReview ? 'Needs review' : 'Pending',
                        attention: account.needsReview,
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
                            child: Text(
                              (account.requestedName?.trim().isEmpty ?? true)
                                  ? 'Choose storefront'
                                  : 'Approve',
                            ),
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

  Future<void> _manageTicket(String id, String action) async {
    if (_processing) return;
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Permanently delete ticket?'),
          content: const Text(
            'This removes the archived report or concern permanently.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete permanently'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || _processing) return;
    }

    setState(() => _processing = true);
    try {
      await widget.appData.manageFeedbackTicket(id, action);
      if (mounted) await _loadCurrentSection();
    } catch (error) {
      if (mounted) {
        _showApprovalMessage(
          _approvalMessage(error, 'Could not change this ticket. Try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Widget _buildFeedbackPage(
    String title,
    List<Map<String, dynamic>> feedback, {
    bool archived = false,
  }) {
    final sorted = [...feedback]
      ..sort((a, b) {
        if (_ticketSort == 'Status') {
          final order = ['New', 'Reviewed', 'Resolved'];
          final byStatus = order
              .indexOf(a['status'])
              .compareTo(order.indexOf(b['status']));
          if (byStatus != 0) return byStatus;
        }
        final dateField = archived ? 'archived_at' : 'created_at';
        final byDate = (a[dateField] as String).compareTo(
          b[dateField] as String,
        );
        return _ticketSort == 'Oldest first' ? byDate : -byDate;
      });

    return RefreshIndicator(
      onRefresh: _loadCurrentSection,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),

          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            initialValue: _ticketSort,
            decoration: const InputDecoration(labelText: 'Sort tickets'),
            items: [
              for (final sort in ['Newest first', 'Oldest first', 'Status'])
                DropdownMenuItem(value: sort, child: Text(sort)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _ticketSort = value);
            },
          ),
          const SizedBox(height: 12),
          if (sorted.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: Text('No submissions found.')),
            ),

          ...sorted.map((item) {
            final id = item['id'] as String;
            final subject = item['subject'] as String? ?? 'No subject';

            final description = item['description'] as String? ?? '';

            final status = item['status'] as String? ?? 'New';

            final createdAt = item['created_at'] as String? ?? '';

            final stallData = item['food_stalls'];

            String stallName = 'General';

            if (stallData is Map) {
              stallName = stallData['name']?.toString() ?? 'General';
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),

                    const SizedBox(height: 8),

                    Text(description),

                    const SizedBox(height: 12),

                    Text('Storefront: $stallName'),

                    StatusLabel(status, attention: status == 'open'),

                    if (createdAt.isNotEmpty)
                      Text(
                        'Submitted: $createdAt',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),

                    const SizedBox(height: 12),

                    if (archived) ...[
                      Text(item['kind'] as String? ?? 'Ticket'),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: _processing
                                ? null
                                : () => _manageTicket(id, 'restore'),
                            child: const Text('Restore'),
                          ),
                          TextButton(
                            onPressed: _processing
                                ? null
                                : () => _manageTicket(id, 'delete'),
                            child: const Text('Delete permanently'),
                          ),
                        ],
                      ),
                    ] else ...[
                      DropdownButtonFormField<String>(
                        key: ValueKey((id, status)),
                        initialValue:
                            const [
                              'New',
                              'Reviewed',
                              'Resolved',
                            ].contains(status)
                            ? status
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Update status',
                        ),
                        items: [
                          for (final state in ['New', 'Reviewed', 'Resolved'])
                            DropdownMenuItem(value: state, child: Text(state)),
                        ],
                        onChanged: _processing
                            ? null
                            : (value) {
                                if (value != null && value != status) {
                                  _updateFeedback(id, value);
                                }
                              },
                      ),
                      TextButton.icon(
                        onPressed: _processing
                            ? null
                            : () => _manageTicket(id, 'archive'),
                        icon: const Icon(Icons.archive_outlined),
                        label: const Text('Archive ticket'),
                      ),
                    ],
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
          final food = Map<String, dynamic>.from(entry.value as Map);

          return Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${index + 1}')),
              title: Text(food['food_name']?.toString() ?? 'Unknown food'),
              subtitle: Text(food['stall_name']?.toString() ?? 'Unknown stall'),
              trailing: Text('${food['saves'] ?? 0} saves'),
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

    final categoryList = categories is List ? categories : [];

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Favorite Category per Stall',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 8),

        const Text('The most popular food category for each storefront.'),

        const SizedBox(height: 16),

        if (categoryList.isEmpty)
          const Text('No favorite category statistics available.'),

        ...categoryList.map((entry) {
          final category = Map<String, dynamic>.from(entry as Map);

          return Card(
            child: ListTile(
              leading: const Icon(Icons.category_outlined),
              title: Text(
                category['stall_name']?.toString() ?? 'Unknown stall',
              ),
              subtitle: Text(
                category['category']?.toString() ?? 'Uncategorized',
              ),
              trailing: Text('${category['saves'] ?? 0} saves'),
            ),
          );
        }),
      ],
    );
  }
}
