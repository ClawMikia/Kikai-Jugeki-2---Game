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
        actions: [Text('${Save.I.credits} CR', style: KJ.t(20, color: KJ.lime))],
        child: Column(children: [
          TabBar(
            labelColor: KJ.gold,
            unselectedLabelColor: KJ.lime,
            indicatorColor: KJ.gold,
            onTap: (_) => Audio.I.sfx('click'),
            tabs: [
              for (int p = 0; p < 4; p++) Tab(text: '${kPeriodNames[p].toUpperCase()} (${Quests.counts[p]})'),
            ],
          ),
          Expanded(
            child: TabBarView(children: [for (int p = 0; p < 4; p++) _list(p)]),
          ),
        ]),
      ),
    );
  }

  Widget _list(int p) {
    final List<Quest> l = Quests.byPeriod[p];
    final int claimable = l.where((Quest q) => Quests.done(q) && !Quests.claimed(q)).length;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          Expanded(child: Text('${l.where(Quests.claimed).length} / ${l.length} completed', style: KJ.t(13, color: KJ.lime))),
          KButton('CLAIM ALL ($claimable)', fontSize: 13, primary: true, onTap: claimable == 0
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
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          itemCount: l.length,
          itemExtent: 74,
          itemBuilder: (BuildContext c, int i) {
            final Quest q = l[i];
            final int pr = Quests.progress(q);
            final bool done = pr >= q.target;
            final bool cl = Quests.claimed(q);
            return Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: KJ.black.withOpacity(0.75),
                border: Border.all(color: cl ? KJ.dark(KJ.gold, 0.6) : (done ? KJ.lime : KJ.gold), width: 1.5),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(q.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(13, color: cl ? KJ.dark(KJ.gold, 0.5) : KJ.gold, ls: 0.3)),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: (pr / q.target).clamp(0.0, 1.0), color: KJ.lime, backgroundColor: KJ.maroon, minHeight: 7),
                    Text('$pr / ${q.target}   -   ${q.credits} CR  +${q.xp} XP', style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.2)),
                  ]),
                ),
                const SizedBox(width: 8),
                KButton(cl ? 'DONE' : 'CLAIM', fontSize: 12, primary: true, onTap: done && !cl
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
