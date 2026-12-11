import 'package:material_ui/material_ui.dart';

import '../widgets/canteen_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_data.dart';
import '../models/food_stall.dart';

class ReportsConcernsScreen extends StatefulWidget {
  const ReportsConcernsScreen({super.key, required this.appData});

  final AppData appData;

  @override
  State<ReportsConcernsScreen> createState() => _ReportsConcernsScreenState();
}

class _ReportsConcernsScreenState extends State<ReportsConcernsScreen> {
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _type = 'Report';
  String? _selectedStallId;
  bool _loading = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_loading) return;
    final subject = _subjectController.text.trim();
    final description = _descriptionController.text.trim();

    if (subject.isEmpty || description.isEmpty) {
      _showMessage('Please complete the subject and description.');
      return;
    }

    setState(() => _loading = true);
    try {
      await widget.appData.submitFeedback(
        kind: _type,
        subject: subject,
        description: description,
        stallId: _selectedStallId,
      );
      if (!mounted) return;
      _subjectController.clear();
      _descriptionController.clear();
      _showMessage('Sent to the administrator.');
    } catch (error) {
      if (mounted) _showMessage('Unable to send feedback: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _callStall(FoodStall stall) async {
    final phone = stall.contactPhone.trim();

    if (phone.isEmpty) {
      _showMessage('This stall has no registered contact number.');
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);

    try {
      final launched = await launchUrl(uri);

      if (!launched && mounted) {
        _showMessage('Unable to open the phone application.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to start the call: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final stalls = widget.appData.stalls;

    return Scaffold(
      appBar: AppBar(title: const Text('Reports & Concerns')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'How can we help?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          const Text(
            'Send feedback or let the Food to Go team '
            'know about a problem.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.history),
              label: const Text('My submissions'),
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => _MyFeedbackScreen(appData: widget.appData),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'Report',
                label: Text('Report'),
                icon: Icon(Icons.flag_outlined),
              ),
              ButtonSegment(
                value: 'Concern',
                label: Text('Concern'),
                icon: Icon(Icons.message_outlined),
              ),
            ],
            selected: {_type},
            onSelectionChanged: _loading
                ? null
                : (selection) {
                    setState(() => _type = selection.first);
                  },
          ),

          const SizedBox(height: 18),

          DropdownButtonFormField<String>(
            initialValue: _selectedStallId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Related food stall (optional)',
            ),
            items: [
              const DropdownMenuItem<String>(
                value: null,
                child: Text('General / Not applicable'),
              ),
              ...stalls.map(
                (stall) => DropdownMenuItem<String>(
                  value: stall.id,
                  child: Text(stall.name),
                ),
              ),
            ],
            onChanged: _loading
                ? null
                : (value) {
                    setState(() => _selectedStallId = value);
                  },
          ),

          const SizedBox(height: 14),

          TextField(
            controller: _subjectController,
            enabled: !_loading,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Subject',
              hintText: 'Enter your subject',
            ),
          ),

          const SizedBox(height: 14),

          TextField(
            controller: _descriptionController,
            enabled: !_loading,
            maxLength: 2000,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Explain your report or concern...',
              alignLabelWithHint: true,
            ),
          ),

          const SizedBox(height: 18),

          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: const Icon(Icons.send),
            label: Text(_loading ? 'Sending…' : 'Submit $_type'),
          ),

          const SizedBox(height: 32),

          Text(
            'Call Stall Staff',
            style: Theme.of(context).textTheme.titleLarge,
          ),

          const SizedBox(height: 8),

          const Text('Contact a food stall directly for immediate assistance.'),

          const SizedBox(height: 12),

          if (stalls.isEmpty) const Text('No food stalls available.'),

          ...stalls.map(
            (stall) => Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.store)),
                title: Text(stall.name),
                subtitle: Text(
                  stall.contactPhone.isEmpty
                      ? 'No phone number registered'
                      : stall.contactPhone,
                ),
                trailing: IconButton(
                  tooltip: 'Call ${stall.name}',
                  icon: const Icon(Icons.call),
                  onPressed: stall.contactPhone.trim().isEmpty
                      ? null
                      : () => _callStall(stall),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyFeedbackScreen extends StatefulWidget {
  const _MyFeedbackScreen({required this.appData});

  final AppData appData;

  @override
  State<_MyFeedbackScreen> createState() => _MyFeedbackScreenState();
}

class _MyFeedbackScreenState extends State<_MyFeedbackScreen> {
  late var _submissions = widget.appData.loadMyFeedback();

  void _refresh() {
    setState(() {
      _submissions = widget.appData.loadMyFeedback();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My submissions'),
      actions: [
        IconButton(
          tooltip: 'Refresh submissions',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder(
      future: _submissions,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final entries = snapshot.data;
        if (entries == null) {
          return PageNotice(
            icon: Icons.inbox_outlined,
            message: 'Could not load submissions.',
            onRetry: _refresh,
          );
        }
        if (entries.isEmpty) {
          return const PageNotice(
            icon: Icons.inbox_outlined,
            message: 'No reports or concerns submitted yet.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final entry in entries)
              Card(
                child: ListTile(
                  title: Text(entry['subject'] as String),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${entry['kind']}'),
                      Text('${entry['description']}'),
                      const SizedBox(height: 6),
                      StatusLabel(
                        '${entry['status']}',
                        attention: entry['status'] == 'open',
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
