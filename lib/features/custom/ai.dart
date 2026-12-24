import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/network/api.dart';
import '../../core/util/json.dart';
import 'flow.dart';

class _Message {
  final bool mine;
  final String text;
  final Json payload;
  const _Message(this.mine, this.text, [this.payload = const {}]);
}

/// Two assistants share this screen: the ERP-grounded one (`/school-ai/ask`)
/// and the general one (`/api/ai/chat`). Conversations stay in memory only.
class AssistantPage extends StatefulWidget {
  final bool grounded;
  const AssistantPage({super.key, required this.grounded});
  @override
  State<AssistantPage> createState() => _AssistantState();
}

class _AssistantState extends State<AssistantPage> {
  static const _starters = [
    'How many students are present today?',
    'Which teachers are unavailable today?',
    'Show upcoming calendar events for the next 7 days',
    'What is the current session pending fee position?',
    'Show pending lesson plans',
  ];
  final _c = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Message>[];
  dynamic _context;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _busy) return;
    final history = [
      for (final m
          in _messages.skip(_messages.length > 8 ? _messages.length - 8 : 0))
        {'role': m.mine ? 'user' : 'assistant', 'content': m.text}
    ];
    setState(() {
      _messages.add(_Message(true, text));
      _busy = true;
      _error = null;
    });
    _c.clear();
    try {
      final r = J.map(widget.grounded
          ? await Api.post('/school-ai/ask',
              {'question': text, 'history': history, 'context': _context})
          : await Api.post('/api/ai/chat', {'message': text}));
      _context = r['context'] ?? _context;
      _messages.add(_Message(
          false,
          J.str(r, 'answer|reply') ??
              'There was not enough school data to answer that.',
          r));
    } catch (e) {
      _error = friendlyError(e);
      _c.text = text;
      _messages.removeLast();
    } finally {
      _busy = false;
      if (mounted) {
        setState(() {});
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(_scroll.position.maxScrollExtent,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.grounded ? 'School AI Assistant' : 'AI Chat')),
        body: Column(children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(Space.gutter),
              children: [
                if (_messages.isEmpty) ...[
                  EmptyState(
                      icon: Icons.auto_awesome_rounded,
                      title: widget.grounded
                          ? 'Ask about your school'
                          : 'Ask anything',
                      message: widget.grounded
                          ? 'Answers use live ERP data you are allowed to see.'
                          : 'General help. Do not share personal details of students.'),
                  if (widget.grounded)
                    Wrap(spacing: Space.s, runSpacing: Space.s, children: [
                      for (final s in _starters)
                        ActionChip(label: Text(s), onPressed: () => _ask(s))
                    ]),
                ],
                for (final m in _messages) _bubble(m),
                if (_busy)
                  const Padding(
                      padding: EdgeInsets.all(Space.m),
                      child: LinearProgressIndicator(minHeight: 2)),
                if (_error != null) ErrorState(_error!),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Space.m),
              child: Row(children: [
                Expanded(
                    child: TextField(
                        controller: _c,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                            hintText: 'Type your question', counterText: ''))),
                const SizedBox(width: Space.s),
                IconButton.filled(
                    tooltip: 'Send',
                    onPressed: _busy ? null : () => _ask(_c.text),
                    icon: const Icon(Icons.send_rounded)),
              ]),
            ),
          ),
        ]),
      );

  Widget _bubble(_Message m) {
    final result = J.map(m.payload['result']);
    final rows = J.list(result['rows']);
    final aggregate = {
      for (final e in J.map(result['aggregate']).entries)
        if (e.value is num || e.value is String) e.key: '${e.value}'
    };
    final evidence = [
      for (final e in J.list(result['evidence']))
        [J.str(e, 'label'), J.str(e, 'count')].whereType<String>().join(' · ')
    ];
    return Column(
        crossAxisAlignment:
            m.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            constraints: const BoxConstraints(maxWidth: 560),
            padding: const EdgeInsets.all(Space.m),
            decoration: BoxDecoration(
                color: m.mine
                    ? context.scheme.primaryContainer
                    : context.scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(Corner.m)),
            child: SelectableText(m.text),
          ),
          for (final e in aggregate.entries) Line(J.humanize(e.key), e.value),
          for (final r in rows)
            ListTile(
                dense: true,
                title: Text(J.str(r, 'title') ?? ''),
                subtitle: Text([J.str(r, 'subtitle'), J.str(r, 'meta')]
                    .whereType<String>()
                    .join('\n'))),
          if (evidence.isNotEmpty)
            Text('Based on: ${evidence.join(', ')}',
                style: context.text.bodySmall),
          if (m.payload['suggested_prompts'] is List)
            Wrap(spacing: Space.s, children: [
              for (final p in (m.payload['suggested_prompts'] as List).take(3))
                ActionChip(label: Text('$p'), onPressed: () => _ask('$p'))
            ]),
        ]);
  }
}

class AiSettingsPage extends StatefulWidget {
  const AiSettingsPage({super.key});
  @override
  State<AiSettingsPage> createState() => _AiSettingsState();
}

class _AiSettingsState extends FlowState<AiSettingsPage> {
  Json data = {};
  final _key = TextEditingController();

  @override
  Future<void> init() async =>
      data = J.map((await fetchMap('/ai-settings'))['data']);

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => flow('AI Settings', [
        Line('Status',
            J.truthy(data['hasApiKey']) ? 'Key saved' : 'No key saved'),
        Line('Key', J.str(data, 'apiKeyMasked') ?? ''),
        const SizedBox(height: Space.l),
        TextField(
            controller: _key,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
                labelText: 'New API key',
                helperText:
                    'Stored on the school server. It is not shown again or kept on this phone.',
                helperMaxLines: 3)),
        const SizedBox(height: Space.l),
        go(
            'Save key',
            _key.text.trim().isEmpty
                ? null
                : () async {
                    if (await confirm(context,
                        title: 'Replace the AI key?',
                        message: 'All AI features use the new key immediately.',
                        action: 'Save')) {
                      await run(() async {
                        await Api.put(
                            '/ai-settings', {'apiKey': _key.text.trim()});
                        _key.clear();
                        await init();
                      }, done: 'Key saved');
                    }
                  },
            icon: Icons.key_rounded),
      ]);
}
