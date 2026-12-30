import 'package:flutter/material.dart';

import '../core/design/components.dart';
import '../core/design/family_kit.dart';
import '../core/design/tokens.dart';
import '../core/network/api.dart';
import '../core/util/json.dart';
import '../services/library_api.dart';

enum LibraryAudience { student, teacher }

/// Books issued to the signed-in student or member of staff.
class LibraryScreen extends StatefulWidget {
  final LibraryAudience audience;
  const LibraryScreen.student({super.key}) : audience = LibraryAudience.student;
  const LibraryScreen.teacher({super.key}) : audience = LibraryAudience.teacher;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _q = '';

  static bool _is(Json r, String status) => J.token(r, 'status') == status;

  /// A book may be returned until the end of the day it is due.
  static bool _overdue(Json r) {
    if (!_is(r, 'issued')) return false;
    final due = J.date(r['due_date']);
    return r['is_overdue'] == true ||
        due != null &&
            DateTime.now().isAfter(DateTime(due.year, due.month, due.day + 1));
  }

  static double _fine(Json r) =>
      J.number(r, 'fine_due|calculated_fine|fine_amount') ?? 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My library')),
        body: AsyncView<List<Json>>(
          load: () async =>
              J.list((await LibraryApi.fetchMyLibrary())['issues']),
          errorText: friendlyError,
          builder: (context, all, reload) {
            final q = _q.trim().toLowerCase();
            final rows = [
              for (final r in all)
                if ([
                  J.str(r, 'book.title'),
                  J.str(r, 'book.author'),
                  J.str(r, 'copy.barcode'),
                  J.str(r, 'status'),
                  if (_overdue(r)) 'overdue',
                ].join(' ').toLowerCase().contains(q))
                  r
            ];
            final out = rows.where((r) => _is(r, 'issued')).toList();
            final past = rows.where((r) => !_is(r, 'issued')).toList();
            final overdue = all.where(_overdue).length;
            final fines = all.fold(0.0, (sum, r) => sum + _fine(r));
            final now = all.where((r) => _is(r, 'issued')).length;
            return FamilyPage(onRefresh: reload, children: [
              if (all.isEmpty)
                const EmptyState(
                    icon: Icons.local_library_rounded,
                    title: 'No books yet',
                    message: 'Books issued to you appear here.')
              else ...[
                PageHero(
                  icon: Icons.local_library_rounded,
                  title: now == 1 ? '1 book with you' : '$now books with you',
                  subtitle: overdue > 0 ? '$overdue overdue' : 'None overdue',
                  child: HeroFigures({
                    'Returned':
                        '${all.where((r) => _is(r, 'returned')).length}',
                    'Lost': '${all.where((r) => _is(r, 'lost')).length}',
                    'Fine due': J.money(fines),
                  }),
                ),
                const SizedBox(height: Space.m),
                TextField(
                    onChanged: (v) => setState(() => _q = v),
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                        hintText: 'Search book, author or barcode',
                        prefixIcon: Icon(Icons.search_rounded))),
                if (rows.isEmpty)
                  const EmptyState(
                      icon: Icons.search_off_rounded, title: 'Nothing matches'),
                if (out.isNotEmpty) const SectionTitle('With you now'),
                for (final r in out) _card(context, r),
                if (past.isNotEmpty) const SectionTitle('Earlier'),
                for (final r in past) _card(context, r),
              ],
            ]);
          },
        ),
      );

  Widget _card(BuildContext context, Json r) {
    final late = _overdue(r);
    final status = late ? 'Overdue' : J.humanize(J.str(r, 'status') ?? '');
    final tone = late
        ? Tone.danger
        : switch (J.token(r, 'status')) {
            'issued' => Tone.info,
            'returned' => Tone.success,
            'lost' || 'damaged' => Tone.danger,
            _ => Tone.neutral,
          };
    final soft = context.text.bodySmall?.copyWith(color: context.tpis.textSoft);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(Icons.menu_book_rounded, color: tone.of(context)),
          const SizedBox(width: Space.m),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(J.str(r, 'book.title') ?? 'Untitled book',
                  style: context.text.titleSmall),
              if (J.str(r, 'book.author') case final String a)
                Text(a, style: soft),
              const SizedBox(height: Space.xs),
              Text('Due ${J.day(r['due_date'])}'),
              Text('Issued ${J.day(r['issue_date'])}', style: soft),
              if (J.str(r, 'copy.barcode') case final String b)
                Text('Barcode $b', style: soft),
              if (_fine(r) > 0)
                Text('Fine ${J.money(_fine(r))}',
                    style: TextStyle(color: context.tpis.danger)),
            ]),
          ),
          if (status.isNotEmpty) ...[
            const SizedBox(width: Space.s),
            StatusPill(status, tone: tone),
          ],
        ]),
      ),
    );
  }
}
