import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../data/gear.dart';
import '../data/quests.dart';
import '../data/workshop.dart';
import '../ui/kj_ui.dart';

/// Shared lacquer card used by workshop items and armory gear.
class _Card extends StatefulWidget {
  final Color tint;
  final Color edge;
  final bool equipped;
  final VoidCallback onTap;
  final Widget child;
  const _Card({required this.tint, required this.edge, required this.equipped, required this.onTap, required this.child});
  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: hover ? 1.025 : 1.0,
          duration: const Duration(milliseconds: 110),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [KJ.mix(KJ.black, widget.tint, widget.equipped ? 0.34 : (hover ? 0.22 : 0.13)), KJ.black.withOpacity(0.9)],
              ),
              border: Border.all(color: widget.edge, width: widget.equipped ? 3 : 1.6),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(color: widget.edge.withOpacity(widget.equipped ? 0.45 : (hover ? 0.3 : 0.08)), blurRadius: widget.equipped ? 14 : 9)],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class WorkshopScreen extends StatefulWidget {
  const WorkshopScreen({super.key});
  @override
  State<WorkshopScreen> createState() => _WorkshopScreenState();
}

class _WorkshopScreenState extends State<WorkshopScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: kTabs.length,
      child: KScaffold(
        title: 'WORKSHOP',
        actions: [
          KButton('ARMORY', fontSize: 14, dense: true, icon: Icons.gavel, onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext c) => const ArmoryScreen()));
            if (mounted) setState(() {});
          }),
          KChip('${Save.I.credits} CR', color: KJ.gold, size: 13),
        ],
        child: Column(children: [
          const SizedBox(height: 8),
          kjTabBar([for (final WTab t in kTabs) '${t.id >= 10 ? '* ' : ''}${t.name.toUpperCase()}'], scroll: true),
          Expanded(
            child: TabBarView(
              children: [
                for (final WTab t in kTabs) _TabGrid(tab: t.id, onChanged: () => setState(() {})),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _TabGrid extends StatefulWidget {
  final int tab;
  final VoidCallback onChanged;
  const _TabGrid({required this.tab, required this.onChanged});
  @override
  State<_TabGrid> createState() => _TabGridState();
}

class _TabGridState extends State<_TabGrid> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  void _tap(WItem it) {
    final Save s = Save.I;
    final bool owned = s.ownedItems[it.tab].contains(it.idx);
    if (owned) {
      if (s.eq[it.tab] != it.idx) {
        s.eq[it.tab] = it.idx;
        s.flush();
        Audio.I.sfx('confirm');
        setState(() {});
        widget.onChanged();
      }
      return;
    }
    if (s.credits < it.price) {
      Audio.I.sfx('denied');
      toast(context, 'Not enough credits (${it.price} CR needed).', c: KJ.maroon);
      return;
    }
    s.credits = s.credits - it.price;
    s.ownedItems[it.tab].add(it.idx);
    s.eq[it.tab] = it.idx;
    s.flush();
    Quests.report('buy', 1);
    Audio.I.sfx('buy');
    setState(() {});
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final Rs rs = Rs.of(context);
    final WTab t = kTabs[widget.tab];
    return Column(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(rs.pad, 8, rs.pad, 0),
        child: Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          KChip('${Workshop.perTab} ITEMS', color: KJ.lime, size: 11),
          KChip('BONUS  ${kStatLabel[t.stat]}', color: KJ.gold, size: 11),
          Text('equipped: ${Workshop.itemAt(widget.tab, Save.I.eq[widget.tab]).name}', style: KJ.t(11, color: KJ.lime, w: FontWeight.w600, ls: 0.4)),
        ]),
      ),
      Expanded(
        child: GridView.builder(
          padding: EdgeInsets.all(rs.pad),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: rs.compact ? 200 : 232, mainAxisExtent: 124, crossAxisSpacing: rs.gap - 2, mainAxisSpacing: rs.gap - 2),
          itemCount: Workshop.perTab,
          itemBuilder: (BuildContext c, int i) {
            final WItem it = Workshop.itemAt(widget.tab, i);
            final bool owned = Save.I.ownedItems[widget.tab].contains(i);
            final bool eq = Save.I.eq[widget.tab] == i;
            final Color rc = it.rarityColor == KJ.maroon ? KJ.gold : it.rarityColor;
            final bool afford = Save.I.credits >= it.price;
            return _Card(
              tint: it.color,
              edge: eq ? KJ.lime : (owned ? KJ.gold : it.rarityColor),
              equipped: eq,
              onTap: () => _tap(it),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: KJ.t(12, ls: 0.2)),
                const SizedBox(height: 2),
                Text(kRarity[it.rarity].toUpperCase(), style: KJ.t(10, color: rc, ls: 0.8)),
                Text('+${(it.bonus * 100).toStringAsFixed(1)}% ${kStatLabel[t.stat]}', maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.1)),
                const Spacer(),
                Row(children: [
                  Icon(eq ? Icons.check_circle : (owned ? Icons.inventory_2 : Icons.shopping_bag), size: 14, color: eq ? KJ.lime : (owned ? KJ.gold : (afford ? KJ.gold : KJ.gold.withOpacity(0.55)))),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(eq ? 'EQUIPPED' : (owned ? 'TAP TO EQUIP' : (it.price == 0 ? 'FREE' : '${it.price} CR')),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(11, color: eq ? KJ.lime : (owned ? KJ.gold : (afford ? KJ.gold : KJ.gold.withOpacity(0.55))))),
                  ),
                ]),
              ]),
            );
          },
        ),
      ),
    ]);
  }
}

class ArmoryScreen extends StatefulWidget {
  const ArmoryScreen({super.key});
  @override
  State<ArmoryScreen> createState() => _ArmoryScreenState();
}

class _ArmoryScreenState extends State<ArmoryScreen> {
  void _tap(Gear g) {
    final Save s = Save.I;
    if (s.ownedGear.contains(g.id)) {
      if (s.eqG[g.kind] != g.id) {
        s.eqG[g.kind] = g.id;
        s.flush();
        Audio.I.sfx('confirm');
        setState(() {});
      }
      return;
    }
    if (s.level < g.reqLevel) {
      Audio.I.sfx('denied');
      toast(context, 'Requires character level ${g.reqLevel}.', c: KJ.maroon);
      return;
    }
    if (s.credits < g.price) {
      Audio.I.sfx('denied');
      toast(context, 'Not enough credits (${g.price} CR needed).', c: KJ.maroon);
      return;
    }
    s.credits = s.credits - g.price;
    s.ownedGear.add(g.id);
    s.eqG[g.kind] = g.id;
    s.flush();
    Quests.report('buy', 1);
    Audio.I.sfx('buy');
    setState(() {});
  }

  String _stats(Gear g) {
    final Map<String, double> p = g.p;
    switch (g.kind) {
      case 2:
        return 'DMG ${p['dmg']!.round()}${p['pellets']! > 1 ? 'x${p['pellets']!.toInt()}' : ''}  ROF ${p['rof']!.toStringAsFixed(1)}  MAG ${p['mag']!.toInt()}';
      case 1:
        return 'DMG ${p['dmg']!.round()}  RANGE ${p['range']!.round()}  CD ${p['cd']!.toStringAsFixed(2)}s';
      case 3:
        return 'DMG ${p['dmg']!.round()}  RADIUS ${p['radius']!.round()}  CARRY ${p['count']!.toInt()}';
      default:
        return 'POWER x${p['power']!.toStringAsFixed(2)}  COOLDOWN ${p['cd']!.toStringAsFixed(1)}s';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    return DefaultTabController(
      length: 5,
      child: KScaffold(
        title: 'ARMORY',
        actions: [KChip('${Save.I.credits} CR   LV ${Save.I.level}', color: KJ.gold, size: 13)],
        child: Column(children: [
          const SizedBox(height: 8),
          kjTabBar([for (final String k in kGearKinds) k.toUpperCase()]),
          Expanded(
            child: TabBarView(children: [
              for (int k = 0; k < 5; k++)
                GridView.builder(
                  padding: EdgeInsets.all(rs.pad),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 290, mainAxisExtent: 138, crossAxisSpacing: rs.gap - 2, mainAxisSpacing: rs.gap - 2),
                  itemCount: 40,
                  itemBuilder: (BuildContext c, int i) {
                    final Gear g = GearDb.ofKind(k)[i];
                    final bool owned = Save.I.ownedGear.contains(g.id);
                    final bool eq = Save.I.eqG[k] == g.id;
                    final bool locked = !owned && Save.I.level < g.reqLevel;
                    return _Card(
                      tint: KJ.maroon,
                      edge: eq ? KJ.lime : (owned ? KJ.gold : KJ.dark(KJ.gold, 0.5)),
                      equipped: eq,
                      onTap: () => _tap(g),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(13)),
                        const SizedBox(height: 2),
                        Text(_stats(g), maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.1)),
                        const SizedBox(height: 2),
                        Text(g.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: KJ.t(10, w: FontWeight.w500, ls: 0.1)),
                        const Spacer(),
                        Row(children: [
                          Icon(eq ? Icons.check_circle : (owned ? Icons.inventory_2 : (locked ? Icons.lock : Icons.shopping_bag)), size: 14, color: eq ? KJ.lime : KJ.gold),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(eq ? 'EQUIPPED' : (owned ? 'TAP TO EQUIP' : (locked ? 'REQUIRES LV ${g.reqLevel}' : '${g.price} CR')),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(11, color: eq ? KJ.lime : (locked ? KJ.gold.withOpacity(0.55) : KJ.gold))),
                          ),
                        ]),
                      ]),
                    );
                  },
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
