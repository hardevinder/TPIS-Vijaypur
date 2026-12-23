import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/session/permission_store.dart';
import 'app_router.dart';
import 'module_groups.dart';
import 'module_item.dart';
import 'module_prefs.dart';

/// Opens a module and remembers it under Recent.
void openModule(BuildContext context, String route) {
  ModulePrefs.instance.visited(route);
  Navigator.pushNamed(context, route);
}

class ModulesTab extends StatefulWidget {
  final String role;
  const ModulesTab({super.key, required this.role});
  @override
  State<ModulesTab> createState() => _ModulesTabState();
}

class _ModulesTabState extends State<ModulesTab> {
  String _q = '';
  ModuleGroup? _group;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable:
            Listenable.merge([PermissionStore.instance, ModulePrefs.instance]),
        builder: (context, _) {
          final all = AppRouter.modulesFor(widget.role);
          final q = _q.toLowerCase();
          final groups = ModuleGroup.group([
            for (final m in all)
              if (q.isEmpty || m.title.toLowerCase().contains(q)) m
          ]);
          final present = ModuleGroup.group(all).keys;
          final shown = [
            for (final e in groups.entries)
              if (_group == null || e.key == _group) e
          ];
          return Scaffold(
            appBar: AppBar(title: const Text('Modules')),
            body: CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
                  child: Readable(
                    maxWidth: 1100,
                    child: Column(children: [
                      TextField(
                          decoration: InputDecoration(
                              hintText: 'Search ${all.length} modules',
                              prefixIcon: const Icon(Icons.search_rounded)),
                          onChanged: (v) => setState(() => _q = v.trim())),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(vertical: Space.m),
                        child: Row(children: [
                          for (final g in present)
                            Padding(
                              padding: const EdgeInsets.only(right: Space.s),
                              child: FilterChip(
                                  label: Text(g.label),
                                  selected: _group == g,
                                  onSelected: (v) =>
                                      setState(() => _group = v ? g : null)),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              if (shown.isEmpty)
                const SliverToBoxAdapter(
                    child: EmptyState(title: 'No module matches')),
              for (final e in shown) ...[
                SliverToBoxAdapter(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: Space.gutter),
                        child: Readable(
                            maxWidth: 1100, child: SectionTitle(e.key.label)))),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
                  sliver: SliverToBoxAdapter(
                      child:
                          Readable(maxWidth: 1100, child: ModuleGrid(e.value))),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: Space.xxl)),
            ]),
          );
        },
      );
}

class ModuleGrid extends StatelessWidget {
  final List<ModuleItem> items;
  const ModuleGrid(this.items, {super.key});

  @override
  Widget build(BuildContext context) =>
      TileGrid(minWidth: 104, children: [for (final m in items) ModuleTile(m)]);
}

class ModuleTile extends StatelessWidget {
  final ModuleItem item;
  const ModuleTile(this.item, {super.key});

  static const _tints = {
    ModuleGroup.academics: Brand.pathseeker,
    ModuleGroup.examinations: Brand.crimson,
    ModuleGroup.communication: Brand.teal,
    ModuleGroup.finance: Brand.leaf,
    ModuleGroup.people: Brand.violet,
    ModuleGroup.transport: Color(0xFF0E7490),
    ModuleGroup.resources: Color(0xFF92622A),
    ModuleGroup.studentLife: Brand.saffron,
    ModuleGroup.administration: Color(0xFF475569),
    ModuleGroup.personal: Brand.pathseeker,
  };

  @override
  Widget build(BuildContext context) {
    final fav = ModulePrefs.instance.isFavourite(item.route);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = _tints[ModuleGroup.of(item)]!;
    return Semantics(
      button: true,
      label: '${item.title}${fav ? ', favourite' : ''}',
      hint: 'Long press for favourite options',
      child: ExcludeSemantics(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openModule(context, item.route),
            onLongPress: () async {
              await ModulePrefs.instance.toggle(item.route);
              if (context.mounted) {
                toast(
                    context,
                    fav
                        ? 'Removed from favourites'
                        : 'Added to favourites on Home');
              }
            },
            child: Stack(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Space.s, Space.m, Space.s, Space.m),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(children: [
                    IconBadge(item.icon,
                        color:
                            dark ? Color.lerp(base, Colors.white, .45) : base),
                    const SizedBox(height: Space.s),
                    Text(item.title,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium),
                  ]),
                ),
              ),
              if (fav)
                const Positioned(
                    top: 6,
                    right: 6,
                    child:
                        Icon(Icons.star_rounded, size: 16, color: Brand.gold)),
            ]),
          ),
        ),
      ),
    );
  }
}
