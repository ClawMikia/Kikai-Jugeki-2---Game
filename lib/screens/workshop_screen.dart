import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../data/gear.dart';
import '../data/quests.dart';
import '../data/workshop.dart';
import '../ui/kj_ui.dart';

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
          KButton('ARMORY', fontSize: 14, icon: Icons.gavel, onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext c) => const ArmoryScreen()));
            if (mounted) setState(() {});
          }),
          const SizedBox(width: 10),
          Text('${Save.I.credits} CR', style: KJ.t(20, color: KJ.lime)),
        ],
        child: Column(children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: KJ.gold,
            unselectedLabelColor: KJ.lime,
            indicatorColor: KJ.gold,
            labelStyle: KJ.t(13),
            unselectedLabelStyle: KJ.t(13, color: KJ.lime),
            onTap: (_) => Audio.I.sfx('click'),
            tabs: [
              for (final WTab t in kTabs) Tab(text: '${t.id >= 10 ? '* ' : ''}${t.name.toUpperCase()}'),
            ],
          ),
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
    final WTab t = kTabs[widget.tab];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text('${Workshop.perTab} ITEMS  -  bonus: ${kStatLabel[t.stat]}   (equipped: ${Workshop.itemAt(widget.tab, Save.I.eq[widget.tab]).name})',
            style: KJ.t(12, color: KJ.lime, ls: 0.4)),
      ),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.all(10),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 210, mainAxisExtent: 118, crossAxisSpacing: 8, mainAxisSpacing: 8),
          itemCount: Workshop.perTab,
          itemBuilder: (BuildContext c, int i) {
            final WItem it = Workshop.itemAt(widget.tab, i);
            final bool owned = Save.I.ownedItems[widget.tab].contains(i);
            final bool eq = Save.I.eq[widget.tab] == i;
            return GestureDetector(
              onTap: () => _tap(it),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: KJ.mix(KJ.black, it.color, eq ? 0.28 : 0.1),
                  border: Border.all(color: eq ? KJ.lime : (owned ? KJ.gold : it.rarityColor), width: eq ? 3 : 1.5),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: KJ.t(12, ls: 0.2)),
                  Text(kRarity[it.rarity].toUpperCase(), style: KJ.t(10, color: it.rarityColor == KJ.maroon ? KJ.gold : it.rarityColor, ls: 0.4)),
                  Text('+${(it.bonus * 100).toStringAsFixed(1)}% ${kStatLabel[t.stat]}', style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.1)),
                  const Spacer(),
                  Text(eq ? 'EQUIPPED' : (owned ? 'OWNED - TAP TO EQUIP' : (it.price == 0 ? 'FREE' : '${it.price} CR')),
                      style: KJ.t(11, color: eq ? KJ.lime : (owned ? KJ.gold : (Save.I.credits >= it.price ? KJ.gold : KJ.maroon)))),
                ]),
              ),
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
    return DefaultTabController(
      length: 5,
      child: KScaffold(
        title: 'ARMORY',
        actions: [Text('${Save.I.credits} CR   LV ${Save.I.level}', style: KJ.t(18, color: KJ.lime))],
        child: Column(children: [
          TabBar(
            labelColor: KJ.gold,
            unselectedLabelColor: KJ.lime,
            indicatorColor: KJ.gold,
            onTap: (_) => Audio.I.sfx('click'),
            tabs: [for (final String k in kGearKinds) Tab(text: k.toUpperCase())],
          ),
          Expanded(
            child: TabBarView(children: [
              for (int k = 0; k < 5; k++)
                GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 260, mainAxisExtent: 128, crossAxisSpacing: 8, mainAxisSpacing: 8),
                  itemCount: 40,
                  itemBuilder: (BuildContext c, int i) {
                    final Gear g = GearDb.ofKind(k)[i];
                    final bool owned = Save.I.ownedGear.contains(g.id);
                    final bool eq = Save.I.eqG[k] == g.id;
                    final bool locked = !owned && Save.I.level < g.reqLevel;
                    return GestureDetector(
                      onTap: () => _tap(g),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: KJ.mix(KJ.black, KJ.maroon, eq ? 0.5 : 0.2),
                          border: Border.all(color: eq ? KJ.lime : (owned ? KJ.gold : KJ.dark(KJ.gold, 0.5)), width: eq ? 3 : 1.5),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(13)),
                          Text(_stats(g), style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.1)),
                          Text(g.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: KJ.t(10, w: FontWeight.w500, ls: 0.1)),
                          const Spacer(),
                          Text(eq ? 'EQUIPPED' : (owned ? 'OWNED - TAP TO EQUIP' : (locked ? 'REQUIRES LV ${g.reqLevel}' : '${g.price} CR')),
                              style: KJ.t(11, color: eq ? KJ.lime : (owned ? KJ.gold : (locked ? KJ.maroon : KJ.gold)))),
                        ]),
                      ),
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
