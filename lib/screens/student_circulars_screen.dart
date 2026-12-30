import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';

class StudentCircularsScreen extends StatefulWidget {
  /// Opened from a notification.
  final String? initialCircularId;
  const StudentCircularsScreen({super.key, this.initialCircularId});

  @override
  State<StudentCircularsScreen> createState() => _StudentCircularsScreenState();
}

class _StudentCircularsScreenState extends State<StudentCircularsScreen> {
  String _q = '';
  bool _withFiles = false, _openedInitial = false;
  int _child = 0;

  Future<(Family, List<Json>)> _load() async {
    final family = await Family.load();
    final rows = J.rows(
        await Api.get('/circulars', {'admissionNumber': family.active}),
        const ['circulars', 'data', 'rows'])
      ..removeWhere((c) => J.token(c, 'audience') == 'teacher')
      ..sort((a, b) => (J.date(b['createdAt']) ?? DateTime(0))
          .compareTo(J.date(a['createdAt']) ?? DateTime(0)));
    if (!_openedInitial && widget.initialCircularId != null) {
      final c = rows
          .where((c) => J.str(c, 'id') == widget.initialCircularId)
          .firstOrNull;
      if (c != null) {
        _openedInitial = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _open(c);
        });
      }
    }
    return (family, rows);
  }

  static String? _file(Json c) => J.str(c, 'fileUrl|file_url')?.trim();

  static String _fileName(String url) {
    final last = Uri.tryParse(url)?.pathSegments.lastOrNull ?? '';
    return last.isEmpty ? 'Attachment' : last;
  }

  static bool _isImage(String url) => RegExp(r'\.(png|jpe?g|gif|webp|bmp)$')
      .hasMatch(_fileName(url).toLowerCase());

  void _open(Json c) {
    final file = _file(c);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (x) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xxl),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(J.dayTime(c['createdAt']),
                  style: x.text.bodySmall?.copyWith(color: x.tpis.textSoft)),
              const SizedBox(height: Space.xs),
              Text(J.str(c, 'title') ?? 'Circular', style: x.text.titleLarge),
              const SizedBox(height: Space.m),
              SelectableText(
                  J.str(c, 'description') ?? 'See the attachment for details.',
                  style: x.text.bodyLarge),
              if (file != null) ...[
                const SizedBox(height: Space.l),
                if (_isImage(file))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Corner.m),
                    child: CachedNetworkImage(
                        imageUrl: AttachmentButton.resolve(file).toString(),
                        memCacheWidth: 1200,
                        placeholder: (_, __) =>
                            const Skeleton(count: 1, height: 180),
                        errorWidget: (_, __, ___) => const SizedBox.shrink()),
                  ),
                AttachmentButton(url: file, name: _fileName(file)),
              ],
            ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Circulars')),
        body: AsyncView<(Family, List<Json>)>(
          reloadKey: _child,
          load: _load,
          errorText: friendlyError,
          builder: (context, d, reload) {
            final (family, all) = d;
            final q = _q.trim().toLowerCase();
            final rows = [
              for (final c in all)
                if ((!_withFiles || _file(c) != null) &&
                    '${c['title']} ${c['description']}'
                        .toLowerCase()
                        .contains(q))
                  c
            ];
            String month(Json c) {
              final at = J.date(c['createdAt']);
              return at == null
                  ? 'Undated'
                  : DateFormat('MMMM yyyy').format(at);
            }

            return FamilyPage(onRefresh: reload, children: [
              ChildSwitcher(
                  students: family.students,
                  active: family.active,
                  onChoose: (a) async {
                    await Family.choose(a);
                    if (mounted) setState(() => _child++);
                  }),
              if (all.isEmpty)
                const EmptyState(
                    icon: Icons.campaign_rounded,
                    title: 'No circulars yet',
                    message: 'Notices from the school appear here.')
              else ...[
                const SizedBox(height: Space.s),
                TextFormField(
                    initialValue: _q, // kept when another child is chosen
                    onChanged: (v) => setState(() => _q = v),
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                        hintText: 'Search circulars',
                        prefixIcon: Icon(Icons.search_rounded))),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: Space.s),
                    child: FilterChip(
                        label: const Text('With attachment'),
                        selected: _withFiles,
                        onSelected: (v) => setState(() => _withFiles = v)),
                  ),
                ),
                if (rows.isEmpty)
                  const EmptyState(
                      icon: Icons.search_off_rounded, title: 'Nothing matches'),
                for (var i = 0; i < rows.length; i++) ...[
                  if (i == 0 || month(rows[i]) != month(rows[i - 1]))
                    SectionTitle(month(rows[i])),
                  _card(context, rows[i]),
                ],
              ],
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, Json c) => Padding(
        padding: const EdgeInsets.only(bottom: Space.m),
        child: TCard(
          onTap: () => _open(c),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const IconBadge(Icons.campaign_rounded),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(J.str(c, 'title') ?? 'Circular',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall),
                    Text(J.dayTime(c['createdAt']),
                        style: context.text.bodySmall
                            ?.copyWith(color: context.tpis.textSoft)),
                    if (J.str(c, 'description') case final String text) ...[
                      const SizedBox(height: Space.xs),
                      Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ]),
            ),
            if (_file(c) != null) ...[
              const SizedBox(width: Space.s),
              Icon(Icons.attach_file_rounded,
                  semanticLabel: 'Has an attachment',
                  size: 20,
                  color: context.tpis.textSoft),
            ],
          ]),
        ),
      );
}
