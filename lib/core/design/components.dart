import 'package:flutter/material.dart';

import 'tokens.dart';

/// Centres content and limits its width on tablets.
class Readable extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const Readable(
      {super.key, required this.child, this.maxWidth = Space.readable});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

class TCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const TCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(Space.l),
      this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Space.xl, bottom: Space.s),
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: Text(title, style: context.text.titleMedium))),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

enum Tone { neutral, info, success, warning, danger }

extension ToneColor on Tone {
  Color of(BuildContext c) => switch (this) {
        Tone.neutral => c.tpis.textSoft,
        Tone.info => c.tpis.info,
        Tone.success => c.tpis.success,
        Tone.warning => c.tpis.warning,
        Tone.danger => c.tpis.danger,
      };
}

/// Maps backend status words to a tone.
Tone toneFor(String? status) {
  final s = (status ?? '').toLowerCase().replaceAll(RegExp(r'[_\- ]'), '');
  if (s.isEmpty) return Tone.neutral;
  bool has(List<String> words) => words.any(s.contains);
  if (has([
    'inactive',
    'reject',
    'cancel',
    'overdue',
    'fail',
    'absent',
    'lost',
    'blacklist',
    'denied',
    'withdrawn',
    'expired',
    'unpaid',
    'disabled'
  ])) {
    return Tone.danger;
  }
  if (has([
    'pending',
    'draft',
    'partial',
    'hold',
    'review',
    'waiting',
    'due',
    'late',
    'requested',
    'unpublish'
  ])) {
    return Tone.warning;
  }
  if (has([
    'active',
    'approve',
    'paid',
    'present',
    'complete',
    'success',
    'publish',
    'issued',
    'returned',
    'accept',
    'verified',
    'enabled',
    'done',
    'resolved',
    'available',
    'collected'
  ])) {
    return Tone.success;
  }
  return Tone.info;
}

class StatusPill extends StatelessWidget {
  final String label;
  final Tone? tone;
  const StatusPill(this.label, {super.key, this.tone});

  @override
  Widget build(BuildContext context) {
    final color = (tone ?? toneFor(label)).of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(99)),
      child: Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.labelMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  const IconBadge(this.icon, {super.key, this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.scheme.primary;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: c.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(size * .3)),
        child: Icon(icon, color: c, size: size * .52),
      ),
    );
  }
}

/// Initials in a tint that stays the same for the same name.
class Monogram extends StatelessWidget {
  final String name;
  final double size;
  const Monogram(this.name, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final words = RegExp(r'[A-Za-z0-9]+')
        .allMatches(name)
        .map((m) => m[0]!)
        .take(2)
        .toList();
    final letters = words.map((w) => w[0].toUpperCase()).join();
    const tints = [
      Brand.pathseeker,
      Brand.teal,
      Brand.violet,
      Brand.saffron,
      Brand.leaf
    ];
    final hash = name.codeUnits.fold(0, (a, b) => (a * 31 + b) & 0xffff);
    final base = tints[hash % tints.length];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: size / 2,
        backgroundColor: base.withValues(alpha: .15),
        child: Text(letters.isEmpty ? '#' : letters,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontSize: size * .36,
                fontWeight: FontWeight.w700,
                color:
                    Color.lerp(base, dark ? Colors.white : Colors.black, .35))),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final String? helper;
  final VoidCallback? onTap;
  const StatTile(
      {super.key,
      required this.label,
      required this.value,
      required this.icon,
      this.color,
      this.helper,
      this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        label: '$label: $value${helper == null ? '' : ', $helper'}',
        child: ExcludeSemantics(
          child: TCard(
            onTap: onTap,
            padding: const EdgeInsets.all(Space.m),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    IconBadge(icon, color: color, size: 34),
                    const Spacer(),
                    if (onTap != null)
                      Icon(Icons.chevron_right_rounded,
                          size: 18, color: context.tpis.textSoft),
                  ]),
                  const SizedBox(height: Space.s),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(value,
                          maxLines: 1,
                          style: context.text.titleLarge?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ]))),
                  Text(label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall
                          ?.copyWith(color: context.tpis.textSoft)),
                  if (helper != null)
                    Text(helper!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall
                            ?.copyWith(color: context.tpis.textSoft)),
                ]),
          ),
        ),
      );
}

/// A wrapping grid whose items keep their natural height, so large fonts
/// never overflow.
class TileGrid extends StatelessWidget {
  final List<Widget> children;
  final double minWidth;
  const TileGrid({super.key, required this.children, this.minWidth = 150});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
        final n = (box.maxWidth / (minWidth * scale)).floor().clamp(1, 6);
        const gap = Space.m;
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += n) {
          final slice = children.skip(i).take(n).toList();
          rows.add(Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
            child: IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < n; j++) ...[
                      if (j > 0) const SizedBox(width: gap),
                      Expanded(
                          child: j < slice.length
                              ? slice[j]
                              : const SizedBox.shrink()),
                    ]
                  ]),
            ),
          ));
        }
        return Column(children: rows);
      });
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;
  const EmptyState(
      {super.key,
      this.icon = Icons.inbox_outlined,
      required this.title,
      this.message,
      this.action,
      this.onAction});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xxl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconBadge(icon, size: 64),
            const SizedBox(height: Space.l),
            Text(title,
                textAlign: TextAlign.center, style: context.text.titleMedium),
            if (message != null) ...[
              const SizedBox(height: Space.xs),
              Text(message!,
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.tpis.textSoft)),
            ],
            if (action != null) ...[
              const SizedBox(height: Space.l),
              FilledButton.tonal(onPressed: onAction, child: Text(action!)),
            ],
          ]),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorState(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
      icon: Icons.cloud_off_rounded,
      title: 'Could not load this',
      message: message,
      action: onRetry == null ? null : 'Try again',
      onAction: onRetry);
}

/// Skeleton rows; the pulse stops when the user asks for reduced motion.
class Skeleton extends StatefulWidget {
  final int count;
  final double height;
  const Skeleton({super.key, this.count = 6, this.height = 76});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.reduceMotion ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: FadeTransition(
          opacity: Tween(begin: 1.0, end: .5).animate(_c),
          child: Column(children: [
            for (var i = 0; i < widget.count; i++)
              Container(
                height: widget.height,
                margin: const EdgeInsets.only(bottom: Space.m),
                decoration: BoxDecoration(
                    color: context.tpis.muted,
                    borderRadius: BorderRadius.circular(Corner.m)),
              ),
          ]),
        ),
      );
}

void toast(BuildContext context, String message, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.clearSnackBars();
  m?.showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? const Color(0xFFA32025) : null,
    duration: Duration(seconds: error ? 5 : 3),
  ));
}

Future<bool> confirm(BuildContext context,
    {required String title,
    String? message,
    String action = 'Confirm',
    bool destructive = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB3262B),
                    foregroundColor: Colors.white)
                : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}

/// Loads data once and shows skeleton, error or content, with pull-to-refresh.
/// Content already on screen stays visible while refreshing.
class AsyncView<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload)
      builder;
  final String Function(Object)? errorText;

  /// Changing this reloads the data (for example a selected class).
  final Object? reloadKey;
  const AsyncView(
      {super.key,
      required this.load,
      required this.builder,
      this.errorText,
      this.reloadKey});

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AsyncView<T> old) {
    super.didUpdateWidget(old);
    if (old.reloadKey != widget.reloadKey) {
      _data = null;
      _load();
    }
  }

  Future<void> _load() async {
    final run = ++_run;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (!mounted || run != _run) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      if (_data != null) toast(context, _message(e), error: true);
    }
  }

  String _message(Object e) => widget.errorText?.call(e) ?? '$e';

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d != null) {
      return RefreshIndicator(
          onRefresh: _load, child: widget.builder(context, d, _load));
    }
    if (_loading) {
      return const SingleChildScrollView(
          padding: EdgeInsets.all(Space.gutter),
          physics: NeverScrollableScrollPhysics(),
          child: Readable(child: Skeleton()));
    }
    return ErrorState(_message(_error ?? ''), onRetry: _load);
  }
}
