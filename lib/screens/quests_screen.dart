import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../data/quests.dart';
import '../ui/kj_ui.dart';

class QuestsScreen extends StatefulWidget {
  const QuestsScreen({super.key});
  @override
  State<QuestsScreen> createState() => _QuestsScreenState();
}

class _QuestsScreenState extends State<QuestsScreen> {
  @override
  void initState() {
    super.initState();
    Quests.cleanup();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: KScaffold(
        title: 'QUESTS',
        actions: [KChip('${Save.I.credits} CR', color: KJ.gold, size: 13)],
        child: Column(children: [
          const SizedBox(height: 8),
          kjTabBar([for (int p = 0; p < 4; p++) '${kPeriodNames[p].toUpperCase()} (${Quests.counts[p]})']),
          Expanded(
            child: TabBarView(children: [for (int p = 0; p < 4; p++) _list(p)]),
          ),
        ]),
      ),
    );
  }

  Widget _list(int p) {
    final Rs rs = Rs.of(context);
    final List<Quest> l = Quests.byPeriod[p];
    final int claimable = l.where((Quest q) => Quests.done(q) && !Quests.claimed(q)).length;
    return Column(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(rs.pad + 2, rs.pad, rs.pad + 2, 0),
        child: Row(children: [
          Expanded(
            child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('${l.where(Quests.claimed).length} / ${l.length} completed', style: KJ.t(13, color: KJ.lime)),
              if (claimable > 0) KChip('$claimable READY', color: KJ.gold, size: 11),
            ]),
          ),
          KButton('CLAIM ALL ($claimable)', fontSize: 13, dense: true, primary: true, icon: Icons.done_all, onTap: claimable == 0
              ? null
              : () {
                  for (final Quest q in l) {
                    Quests.claim(q);
                  }
                  Save.I.flush();
                  Audio.I.sfx('quest');
                  setState(() {});
                }),
        ]),
      ),
      Expanded(
        child: GridView.builder(
          padding: EdgeInsets.all(rs.pad),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 620,
            mainAxisExtent: 82,
            crossAxisSpacing: rs.gap,
            mainAxisSpacing: rs.gap - 4,
          ),
          itemCount: l.length,
          itemBuilder: (BuildContext c, int i) {
            final Quest q = l[i];
            final int pr = Quests.progress(q);
            final bool done = pr >= q.target;
            final bool cl = Quests.claimed(q);
            final bool ready = done && !cl;
            final Color edge = cl ? KJ.dark(KJ.gold, 0.6) : (done ? KJ.lime : KJ.gold);
            return Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [KJ.mix(KJ.black, KJ.maroon, ready ? 0.6 : 0.3), KJ.black.withOpacity(0.85)]),
                border: Border.all(color: edge, width: ready ? 2.2 : 1.5),
                borderRadius: BorderRadius.circular(10),
                boxShadow: ready ? [BoxShadow(color: KJ.lime.withOpacity(0.3), blurRadius: 12)] : const [],
              ),
              child: Row(children: [
                Icon(cl ? Icons.check_circle : (done ? Icons.redeem : Icons.flag), color: cl ? KJ.dark(KJ.gold, 0.5) : edge, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(q.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(13, color: cl ? KJ.dark(KJ.gold, 0.5) : KJ.gold, ls: 0.3)),
                    const SizedBox(height: 5),
                    KjBar((pr / q.target).clamp(0.0, 1.0).toDouble(), color: KJ.lime, height: 8),
                    const SizedBox(height: 3),
                    Text('$pr / ${q.target}   -   ${q.credits} CR  +${q.xp} XP', maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.2)),
                  ]),
                ),
                const SizedBox(width: 8),
                KButton(cl ? 'DONE' : 'CLAIM', fontSize: 12, dense: true, primary: true, onTap: ready
                    ? () {
                        if (Quests.claim(q)) {
                          Save.I.flush();
                          Audio.I.sfx('quest');
                          setState(() {});
                        }
                      }
                    : null),
              ]),
            );
          },
        ),
      ),
    ]);
  }
}
