import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/constants.dart';
import '../session/session_vault.dart';
import '../util/json.dart';
import '../widgets/document_viewer.dart';
import 'components.dart';
import 'tokens.dart';

/// Pieces shared by the pages families use every day.

/// Coloured page header. Text on it is always white; keep it to one per page.
class PageHero extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget? child;
  const PageHero(
      {super.key,
      required this.title,
      this.subtitle,
      required this.icon,
      this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Space.l),
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Brand.midnight, Brand.pathseeker],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(Corner.l)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(title,
                          style: context.text.titleLarge
                              ?.copyWith(color: Colors.white)),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!,
                          style: context.text.bodyMedium
                              ?.copyWith(color: const Color(0xD9FFFFFF))),
                    ],
                  ]),
            ),
            const SizedBox(width: Space.m),
            ExcludeSemantics(
                child: Icon(icon, color: Brand.goldSoft, size: 32)),
          ]),
          if (child != null) ...[const SizedBox(height: Space.l), child!],
        ]),
      );
}

/// A figure inside a [PageHero].
class HeroFigure extends StatelessWidget {
  final String label, value;
  const HeroFigure(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(children: [
          FittedBox(
              child: Text(value,
                  style: context.text.titleLarge?.copyWith(
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()]))),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall
                  ?.copyWith(color: const Color(0xD9FFFFFF))),
        ]),
      );
}

class HeroFigures extends StatelessWidget {
  final Map<String, String> figures;
  const HeroFigures(this.figures, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(vertical: Space.m, horizontal: Space.xs),
        decoration: BoxDecoration(
            color: const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(Corner.m)),
        child: Row(children: [
          for (final e in figures.entries)
            Expanded(child: HeroFigure(e.key, e.value)),
        ]),
      );
}

/// Icon, text and optional trailing widget in the tone's colour.
class ToneNote extends StatelessWidget {
  final IconData icon;
  final String text;
  final Tone tone;
  final Widget? trailing;
  const ToneNote(this.icon, this.text,
      {super.key, this.tone = Tone.info, this.trailing});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Space.m),
        decoration: BoxDecoration(
            color: tone.of(context).withValues(alpha: .12),
            borderRadius: BorderRadius.circular(Corner.s)),
        child: Row(children: [
          Icon(icon, color: tone.of(context), size: 20),
          const SizedBox(width: Space.m),
          Expanded(child: Text(text)),
          if (trailing != null) trailing!,
        ]),
      );
}

/// The signed-in student and their siblings, saved at sign-in.
class Family {
  final List<Json> students;

  /// Admission numbers as stored; compare them with [same].
  final String loggedIn, active;
  const Family(this.students, this.loggedIn, this.active);

  static String clean(Object? v) =>
      '${v ?? ''}'.trim().replaceAll('/', '-').toLowerCase();
  static bool same(Object? a, Object? b) => clean(a) == clean(b);

  bool get isSibling => active.isNotEmpty && !same(active, loggedIn);

  Json? get activeStudent =>
      students.where((s) => same(s['admission_number'], active)).firstOrNull;

  String get activeName => J.str(activeStudent ?? const {}, 'name') ?? '';

  /// "V - A", from whichever shape the server used.
  static String classOf(Json? s) => s == null
      ? ''
      : [
          J.str(s, 'class.name|class.class_name|Class.class_name|class_name'),
          J.str(s,
              'section.name|section.section_name|Section.section_name|section_name'),
        ].whereType<String>().join(' - ');

  static Future<Family> load() async {
    final p = await SharedPreferences.getInstance();
    final students = <Json>[];
    try {
      final f = J.map(jsonDecode(p.getString('family') ?? '{}'));
      if (f['student'] is Map) {
        students.add({...J.map(f['student']), 'isSelf': true});
      }
      students.addAll(J.list(f['siblings']));
    } catch (_) {}
    final me = p.getString('username') ?? '';
    return Family(students, me, p.getString('activeStudentAdmission') ?? me);
  }

  /// Shown by every page until changed again. The second name is read by the
  /// fee and circular pages.
  static Future<void> choose(String admission) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('activeStudentAdmission', admission);
    await p.setString('selectedStudentAdmissionNumber', admission);
  }
}

/// Chips to change the child. Hidden when there is only one.
class ChildSwitcher extends StatelessWidget {
  final List<Json> students;
  final String active;
  final ValueChanged<String> onChoose;
  const ChildSwitcher(
      {super.key,
      required this.students,
      required this.active,
      required this.onChoose});

  @override
  Widget build(BuildContext context) {
    if (students.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.m),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final s in students)
            Padding(
              padding: const EdgeInsets.only(right: Space.s),
              child: ChoiceChip(
                avatar: Monogram(J.str(s, 'name') ?? '', size: 24),
                showCheckmark: false,
                label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                        [
                          J.str(s, 'name|admission_number') ?? 'Student',
                          Family.classOf(s)
                        ].where((e) => e.isNotEmpty).join(' · '),
                        overflow: TextOverflow.ellipsis)),
                selected: Family.same(s['admission_number'], active),
                onSelected: (_) => onChoose('${s['admission_number'] ?? ''}'),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Page body: pull to refresh, tablet width, bottom space.
class FamilyPage extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final double maxWidth;
  const FamilyPage(
      {super.key,
      required this.onRefresh,
      required this.children,
      this.maxWidth = Space.readable});

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(Space.gutter, Space.s, Space.gutter,
          Space.xxl + MediaQuery.paddingOf(context).bottom),
      children: [
        Readable(
            maxWidth: maxWidth,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children)),
      ],
    );
    // AsyncView brings its own; two would load everything twice.
    return context.findAncestorWidgetOfExactType<RefreshIndicator>() != null
        ? list
        : RefreshIndicator(onRefresh: onRefresh, child: list);
  }
}

/// Downloads a school attachment into app storage and opens it. The session
/// token goes to the school server only, never to another host.
class AttachmentButton extends StatefulWidget {
  final String url;
  final String name;
  const AttachmentButton({super.key, required this.url, required this.name});

  static Uri resolve(String url) => url.startsWith('http')
      ? Uri.parse(url)
      : Uri.parse(
          '${Constants.apiBase}/${url.replaceFirst(RegExp('^/+'), '')}');

  static String safeName(String name) {
    final s = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
    return s.isEmpty || s == '.' || s == '..' ? 'Attachment' : s;
  }

  @override
  State<AttachmentButton> createState() => _AttachmentButtonState();
}

class _AttachmentButtonState extends State<AttachmentButton> {
  bool _busy = false;
  String? _saved;

  Future<void> _open() async {
    if (_busy) return;
    if (_saved == null) {
      setState(() => _busy = true);
      try {
        final uri = AttachmentButton.resolve(widget.url);
        final token = SessionVault.token;
        final r = await http.get(uri, headers: {
          if (token != null && uri.host == Uri.parse(Constants.apiBase).host)
            'Authorization': 'Bearer $token',
        });
        if (r.statusCode != 200 || r.bodyBytes.isEmpty) {
          throw HttpException('${r.statusCode}');
        }
        final dir = await documentCache(); // emptied at sign-out
        final f = File('${dir.path}/${AttachmentButton.safeName(widget.name)}');
        await f.writeAsBytes(r.bodyBytes, flush: true);
        _saved = f.path;
      } catch (_) {
        if (mounted) {
          toast(context, 'The file could not be downloaded. Please try again.',
              error: true);
        }
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    final result = await OpenFilex.open(_saved!);
    if (result.type != ResultType.done && mounted) {
      toast(context, 'No app on this phone can open this file.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        enabled: widget.url.isNotEmpty,
        leading: const IconBadge(Icons.attach_file_rounded, size: 40),
        title: Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: _busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, semanticsLabel: 'Downloading'))
            : Icon(_saved == null
                ? Icons.download_rounded
                : Icons.open_in_new_rounded),
        onTap: _open,
      );
}
