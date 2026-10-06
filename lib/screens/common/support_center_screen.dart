import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/constants.dart';
import '../../services/support_center_api.dart';

String _pretty(dynamic value) {
  final text = (value ?? '').toString().replaceAll('_', ' ').trim();
  if (text.isEmpty) return '';
  return text
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

Color _priorityColor(String value) {
  switch (value) {
    case 'urgent':
      return Colors.red.shade700;
    case 'high':
      return Colors.deepOrange.shade700;
    case 'low':
      return Colors.green.shade700;
    default:
      return Colors.amber.shade800;
  }
}

Color _statusColor(String value) {
  switch (value) {
    case 'resolved':
      return Colors.green.shade700;
    case 'closed':
      return Colors.blueGrey;
    case 'waiting_for_user':
      return Colors.amber.shade900;
    case 'in_progress':
    case 'assigned':
      return Colors.deepPurple;
    default:
      return Colors.blue.shade700;
  }
}

class SupportCenterScreen extends StatefulWidget {
  const SupportCenterScreen({super.key});

  @override
  State<SupportCenterScreen> createState() => _SupportCenterScreenState();
}

class _SupportCenterScreenState extends State<SupportCenterScreen> {
  List<Map<String, dynamic>> _tickets = [];
  bool _loading = true;
  String _status = '';
  String? _error;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final tickets = await SupportCenterApi.tickets(status: _status);
      if (mounted) {
        setState(() {
          _tickets = tickets;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted && !silent) setState(() => _error = error.toString());
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _createTicket() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const SupportCreateTicketScreen(),
      ),
    );
    if (created == true) _load();
  }

  Future<void> _openTicket(Map<String, dynamic> ticket) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SupportTicketDetailScreen(
          ticketNumber: ticket['ticket_no']?.toString() ?? '',
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        actions: [
          IconButton(
            onPressed: _load,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTicket,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Raise Ticket'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: .45),
            child: DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(
                labelText: 'Status',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: '', child: Text('All tickets')),
                DropdownMenuItem(value: 'open', child: Text('Open')),
                DropdownMenuItem(
                  value: 'in_progress',
                  child: Text('In Progress'),
                ),
                DropdownMenuItem(
                  value: 'waiting_for_user',
                  child: Text('Waiting for User'),
                ),
                DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                DropdownMenuItem(value: 'closed', child: Text('Closed')),
              ],
              onChanged: (value) {
                setState(() => _status = value ?? '');
                _load();
              },
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _ErrorView(message: _error!, retry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: _tickets.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 150),
                Center(child: Text('No support tickets yet.')),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
              itemCount: _tickets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 9),
              itemBuilder: (_, index) {
                final ticket = _tickets[index];
                final status = ticket['status']?.toString() ?? 'open';
                final priority = ticket['priority']?.toString() ?? 'medium';
                final assignee = ticket['assignee'];
                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openTicket(ticket),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ticket['ticket_no']?.toString() ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                              _Badge(
                                text: _pretty(priority),
                                color: _priorityColor(priority),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            ticket['subject']?.toString() ?? 'Support ticket',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Row(
                            children: [
                              _Badge(
                                text: _pretty(status),
                                color: _statusColor(status),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  assignee is Map && assignee['name'] != null
                                      ? 'Assigned to ${assignee['name']}'
                                      : 'Awaiting assignment',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class SupportCreateTicketScreen extends StatefulWidget {
  const SupportCreateTicketScreen({super.key});

  @override
  State<SupportCreateTicketScreen> createState() =>
      _SupportCreateTicketScreenState();
}

class _SupportCreateTicketScreenState extends State<SupportCreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _module = TextEditingController();
  final _description = TextEditingController();
  String _category = 'app_technical';
  String _priority = 'medium';
  bool _sendPriority = true;
  bool _busy = false;
  List<XFile> _files = [];

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    final preferences = await SharedPreferences.getInstance();
    final role = (preferences.getString('activeRole') ??
            preferences.getString('role') ??
            '')
        .toLowerCase();
    if (mounted) {
      setState(() => _sendPriority = role != 'student' && role != 'parent');
    }
  }

  @override
  void dispose() {
    _subject.dispose();
    _module.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    final files = await openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Support files',
          extensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf', 'txt', 'docx'],
        ),
      ],
    );
    if (mounted) setState(() => _files = files.take(5).toList());
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await SupportCenterApi.create(
        subject: _subject.text.trim(),
        description: _description.text.trim(),
        category: _category,
        module: _module.text.trim(),
        priority: _priority,
        sendPriority: _sendPriority,
        filePaths: _files.map((file) => file.path).toList(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Support ticket created.')),
        );
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Raise Support Ticket')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _subject,
              decoration: const InputDecoration(
                labelText: 'Subject',
                border: OutlineInputBorder(),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Subject is required'
                  : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'app_technical',
                  child: Text('ERP / App Technical Problem'),
                ),
                DropdownMenuItem(
                  value: 'login',
                  child: Text('Login / Account'),
                ),
                DropdownMenuItem(
                  value: 'fee_payment',
                  child: Text('Fee / Payment'),
                ),
                DropdownMenuItem(
                  value: 'examination',
                  child: Text('Examination / Marks'),
                ),
                DropdownMenuItem(
                  value: 'attendance',
                  child: Text('Attendance'),
                ),
                DropdownMenuItem(
                  value: 'academic',
                  child: Text('Academic'),
                ),
                DropdownMenuItem(
                  value: 'transport',
                  child: Text('Transport'),
                ),
                DropdownMenuItem(value: 'reports', child: Text('Reports')),
                DropdownMenuItem(value: 'other', child: Text('Other')),
              ],
              onChanged: (value) {
                setState(() => _category = value ?? 'other');
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _module,
              decoration: const InputDecoration(
                labelText: 'Module (optional)',
                hintText: 'Examination, Fees, Attendance…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            if (_sendPriority) ...[
              DropdownButtonFormField<String>(
                initialValue: _priority,
                decoration: const InputDecoration(
                  labelText: 'Priority',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'low', child: Text('Low')),
                  DropdownMenuItem(value: 'medium', child: Text('Medium')),
                  DropdownMenuItem(value: 'high', child: Text('High')),
                  DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                ],
                onChanged: (value) {
                  setState(() => _priority = value ?? 'medium');
                },
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _description,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'What happened and what were you trying to do?',
                border: OutlineInputBorder(),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Description is required'
                  : null,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickFiles,
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(
                _files.isEmpty
                    ? 'Add screenshots / files'
                    : '${_files.length} file(s) selected',
              ),
            ),
            if (_files.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _files.map((file) => file.name).join(', '),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_busy ? 'Submitting…' : 'Submit Ticket'),
            ),
          ],
        ),
      ),
    );
  }
}

class SupportTicketDetailScreen extends StatefulWidget {
  final String ticketNumber;

  const SupportTicketDetailScreen({
    super.key,
    required this.ticketNumber,
  });

  @override
  State<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState extends State<SupportTicketDetailScreen> {
  Map<String, dynamic>? _ticket;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final _reply = TextEditingController();
  List<XFile> _files = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ticket = await SupportCenterApi.ticket(widget.ticketNumber);
      if (mounted) setState(() => _ticket = ticket);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickFiles() async {
    final files = await openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Support files',
          extensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf', 'txt', 'docx'],
        ),
      ],
    );
    if (mounted) setState(() => _files = files.take(5).toList());
  }

  Future<void> _sendReply() async {
    if (_reply.text.trim().isEmpty && _files.isEmpty) return;
    setState(() => _busy = true);
    try {
      final ticket = await SupportCenterApi.reply(
        widget.ticketNumber,
        message: _reply.text.trim(),
        filePaths: _files.map((file) => file.path).toList(),
      );
      if (mounted) {
        setState(() {
          _ticket = ticket;
          _reply.clear();
          _files = [];
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reopen() async {
    setState(() => _busy = true);
    try {
      final ticket = await SupportCenterApi.reopen(widget.ticketNumber);
      if (mounted) setState(() => _ticket = ticket);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ticketNumber),
        actions: [
          IconButton(
            onPressed: _load,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(message: _error!, retry: _load)
              : ticket == null || ticket.isEmpty
                  ? const Center(child: Text('Ticket not found.'))
                  : _buildTicket(ticket),
    );
  }

  Widget _buildTicket(Map<String, dynamic> ticket) {
    final status = ticket['status']?.toString() ?? 'open';
    final rawMessages = ticket['messages'];
    final Iterable<Map<dynamic, dynamic>> messages = rawMessages is List
        ? rawMessages.whereType<Map>()
        : const <Map<dynamic, dynamic>>[];

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: .45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ticket['subject']?.toString() ?? '',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Badge(
                    text: _pretty(ticket['priority']),
                    color: _priorityColor(
                      ticket['priority']?.toString() ?? 'medium',
                    ),
                  ),
                  _Badge(text: _pretty(status), color: _statusColor(status)),
                  _Badge(
                    text: _pretty(ticket['category']),
                    color: Colors.blueGrey,
                  ),
                ],
              ),
              if (status == 'resolved' || status == 'closed') ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _reopen,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Reopen Ticket'),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: messages.map(_messageBubble).toList(),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _reply,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Reply to ${Constants.appName} Support…',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    IconButton(
                      onPressed: _busy ? null : _pickFiles,
                      tooltip: 'Attach file',
                      icon: Badge(
                        isLabelVisible: _files.isNotEmpty,
                        label: Text('${_files.length}'),
                        child: const Icon(Icons.attach_file_rounded),
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _busy ? null : _sendReply,
                      icon: const Icon(Icons.send_rounded),
                      label: Text(_busy ? 'Sending…' : 'Send'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _messageBubble(Map rawMessage) {
    final message = Map<String, dynamic>.from(rawMessage);
    final fromSupport = message['sender_type'] == 'support_user';
    final attachments = message['attachments'];
    return Align(
      alignment: fromSupport ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fromSupport
              ? Colors.white
              : Theme.of(context)
                  .colorScheme
                  .primaryContainer
                  .withValues(alpha: .55),
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message['sender_name']?.toString() ??
                  (fromSupport ? '${Constants.appName} Support' : 'You'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(message['message']?.toString() ?? ''),
            if (attachments is List && attachments.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                '${attachments.length} attachment(s)',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() retry;

  const _ErrorView({required this.message, required this.retry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 42,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: retry, child: const Text('Try Again')),
          ],
        ),
      ),
    );
  }
}
