import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../data/maps.dart';
import '../game/sim_types.dart';
import '../ui/kj_ui.dart';
import 'game_screen.dart';

class CampaignMapScreen extends StatefulWidget {
  const CampaignMapScreen({super.key});
  @override
  State<CampaignMapScreen> createState() => _CampaignMapScreenState();
}

class _CampaignMapScreenState extends State<CampaignMapScreen> with SingleTickerProviderStateMixin {
  int selected = 0;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void initState() {
    super.initState();
    Audio.I.music('map');
    // select the first map that is not fully cleared
    final List<int> cl = Save.I.cleared;
    for (int i = 0; i < Maps.all.length; i++) {
      selected = i;
      if (cl[i] < Maps.all[i].stages) break;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool _unlocked(int i) => Save.I.mapUnlocked(i, Maps.stageCounts);

  void _tap(Offset p, Size s) {
    int best = -1;
    double bd = 26;
    for (final MapDef m in Maps.all) {
      final double d = (Offset(m.nx * s.width, m.ny * s.height) - p).distance;
      if (d < bd) {
        bd = d;
        best = m.index;
      }
    }
    if (best >= 0) {
      Audio.I.sfx(_unlocked(best) ? 'click' : 'denied');
      setState(() => selected = best);
    }
  }

  Future<void> _enter() async {
    if (!_unlocked(selected)) {
      Audio.I.sfx('denied');
      toast(context, 'Clear every stage of the previous map first.', c: KJ.maroon);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext c) => StageTrailScreen(mapIndex: selected)));
    Audio.I.music('map');
    if (mounted) setState(() {});
  }

  Widget _info() {
    final MapDef m = Maps.all[selected];
    final int cl = Save.I.cleared[selected];
    final bool un = _unlocked(selected);
    return KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('CHAPTER ${selected + 1} / ${Maps.all.length}', style: KJ.t(13, color: KJ.lime)),
          Text(m.name.toUpperCase(), style: KJ.t(22)),
          Text(m.region.toUpperCase(), style: KJ.t(13, color: KJ.lime)),
          const SizedBox(height: 8),
          Text(m.blurb, style: KJ.t(13, w: FontWeight.w500, ls: 0.3)),
          const SizedBox(height: 10),
          Text('${m.stages} STAGES   -   $cl CLEARED', style: KJ.t(14)),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: cl / m.stages, color: KJ.gold, backgroundColor: KJ.maroon, minHeight: 8),
          const SizedBox(height: 12),
          KButton(un ? (cl >= m.stages ? 'REPLAY STAGES' : 'ENTER MAP') : 'LOCKED', primary: true, width: double.infinity, onTap: un ? _enter : null),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return KScaffold(
      title: 'CAMPAIGN  -  SEOUL PROTOCOL',
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        final bool wide = bc.maxWidth > 760;
        final Widget map = Padding(
          padding: const EdgeInsets.all(10),
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.78,
              child: LayoutBuilder(builder: (BuildContext c2, BoxConstraints b2) {
                final Size s = Size(b2.maxWidth, b2.maxHeight);
                return GestureDetector(
                  onTapDown: (TapDownDetails d) => _tap(d.localPosition, s),
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (BuildContext c3, Widget? w) => CustomPaint(
                      size: s,
                      painter: _WorldMapPainter(selected, Save.I.cleared, _c.value),
                    ),
                  ),
                );
              }),
            ),
          ),
        );
        if (wide) {
          return Row(children: [
            Expanded(child: map),
            SizedBox(width: 340, child: Padding(padding: const EdgeInsets.fromLTRB(0, 10, 12, 10), child: _info())),
          ]);
        }
        return Column(children: [
          Expanded(child: map),
          SizedBox(height: 230, child: Padding(padding: const EdgeInsets.all(8), child: _info())),
        ]);
      }),
    );
  }
}

class _WorldMapPainter extends CustomPainter {
  final int selected;
  final List<int> cleared;
  final double t;
  _WorldMapPainter(this.selected, this.cleared, this.t);

  @override
  void paint(Canvas c, Size s) {
    final Rect r = Offset.zero & s;
    c.drawRect(r, Paint()..color = KJ.mix(KJ.black, KJ.maroon, 0.12));
    final Paint grid = Paint()
      ..color = KJ.lime.withOpacity(0.08)
      ..strokeWidth = 1;
    for (double x = 0; x < s.width; x += 30) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), grid);
    }
    for (double y = 0; y < s.height; y += 30) {
      c.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    // peninsula
    final Path land = Path();
    for (int i = 0; i < Maps.outline.length; i++) {
      final Offset o = Offset(Maps.outline[i][0] * s.width, Maps.outline[i][1] * s.height);
      if (i == 0) {
        land.moveTo(o.dx, o.dy);
      } else {
        land.lineTo(o.dx, o.dy);
      }
    }
    land.close();
    land.addOval(Rect.fromCenter(center: Offset(0.24 * s.width, 0.945 * s.height), width: 0.18 * s.width, height: 0.05 * s.height));
    land.addOval(Rect.fromCenter(center: Offset(0.94 * s.width, 0.34 * s.height), width: 14, height: 14));
    land.addOval(Rect.fromCenter(center: Offset(0.96 * s.width, 0.46 * s.height), width: 9, height: 9));
    c.drawPath(land, Paint()..color = KJ.mix(KJ.black, KJ.lime, 0.12));
    c.drawPath(
        land,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = KJ.gold);
    // DMZ
    final Paint dmz = Paint()
      ..color = KJ.maroon
      ..strokeWidth = 2;
    for (double x = 0.28 * s.width; x < 0.62 * s.width; x += 14) {
      c.drawLine(Offset(x, 0.09 * s.height), Offset(x + 7, 0.09 * s.height), dmz);
    }
    // path
    for (int i = 0; i < Maps.all.length - 1; i++) {
      final MapDef a = Maps.all[i], b = Maps.all[i + 1];
      final bool done = cleared[i] >= a.stages;
      c.drawLine(
          Offset(a.nx * s.width, a.ny * s.height),
          Offset(b.nx * s.width, b.ny * s.height),
          Paint()
            ..strokeWidth = done ? 2.5 : 1.2
            ..color = done ? KJ.gold.withOpacity(0.9) : KJ.gold.withOpacity(0.2));
    }
    // nodes
    for (final MapDef m in Maps.all) {
      final Offset o = Offset(m.nx * s.width, m.ny * s.height);
      final bool un = m.index == 0 || cleared[m.index - 1] >= Maps.all[m.index - 1].stages;
      final bool done = cleared[m.index] >= m.stages;
      final bool sel = m.index == selected;
      final Color col = done ? KJ.gold : (un ? KJ.lime : KJ.dark(KJ.maroon, 0.2));
      if (un && !done) {
        c.drawCircle(o, 11 + 4 * math.sin(t * 2 * math.pi), Paint()..color = KJ.lime.withOpacity(0.25));
      }
      c.drawCircle(o, 7, Paint()..color = KJ.black);
      c.drawCircle(
          o,
          7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = col);
      c.drawCircle(o, 3, Paint()..color = col);
      if (sel) {
        c.drawCircle(
            o,
            14,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = KJ.gold);
        final TextPainter tp = TextPainter(
          text: TextSpan(text: '${m.index + 1}. ${m.name}', style: KJ.t(12)),
          textDirection: TextDirection.ltr,
        )..layout();
        final double x = (o.dx - tp.width / 2).clamp(2.0, s.width - tp.width - 2);
        c.drawRect(Rect.fromLTWH(x - 4, o.dy - 36, tp.width + 8, tp.height + 4), Paint()..color = KJ.black.withOpacity(0.85));
        tp.paint(c, Offset(x, o.dy - 34));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WorldMapPainter old) => true;
}

class StageTrailScreen extends StatefulWidget {
  final int mapIndex;
  const StageTrailScreen({super.key, required this.mapIndex});
  @override
  State<StageTrailScreen> createState() => _StageTrailScreenState();
}

class _StageTrailScreenState extends State<StageTrailScreen> {
  late final ScrollController _sc;
  static const double rowH = 92;

  @override
  void initState() {
    super.initState();
    final int cl = Save.I.cleared[widget.mapIndex];
    final MapDef m = Maps.all[widget.mapIndex];
    final double off = (math.min(cl, m.stages - 1) * rowH) - 140;
    _sc = ScrollController(initialScrollOffset: math.max(0, off));
    Audio.I.music('map');
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  static String objectiveName(int stage, bool boss) {
    if (boss) return 'BOSS';
    switch (stage % 3) {
      case 1:
        return 'EXTRACT';
      case 2:
        return 'PURGE';
      default:
        return 'CORES';
    }
  }

  Future<void> _start(int stage) async {
    final MapDef m = Maps.all[widget.mapIndex];
    final int? d = await pickDifficulty(context, '${m.name.toUpperCase()}  -  STAGE $stage');
    if (d == null || !mounted) return;
    Audio.I.sfx('confirm');
    final GameConfig cfg = GameConfig(mode: 0, mapIndex: widget.mapIndex, stage: stage, stageCount: m.stages, diff: d, seed: 1);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext c) => GameScreen(cfg: cfg, loadouts: {0: Loadout.fromSave()}, names: {0: Save.I.name}),
    ));
    Audio.I.music('map');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final MapDef m = Maps.all[widget.mapIndex];
    final int cl = Save.I.cleared[widget.mapIndex];
    return KScaffold(
      title: '${m.name.toUpperCase()}  (${m.region})',
      actions: [Text('$cl / ${m.stages}', style: KJ.t(18, color: KJ.lime))],
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        final double w = math.min(bc.maxWidth, 560);
        return Center(
          child: SizedBox(
            width: w,
            child: ListView.builder(
              controller: _sc,
              itemCount: m.stages + 1,
              itemExtent: rowH,
              itemBuilder: (BuildContext c, int i) {
                if (i == m.stages) {
                  return Center(child: Text('END OF CHAPTER ${widget.mapIndex + 1}', style: KJ.t(14, color: KJ.lime)));
                }
                final int stage = i + 1;
                final bool un = stage <= cl + 1;
                final bool done = stage <= cl;
                final bool boss = stage == m.stages;
                final int stars = Save.I.starsOf(widget.mapIndex, stage);
                final double fx = 0.5 + 0.30 * math.sin(i * 0.85);
                final double nx = 0.5 + 0.30 * math.sin((i + 1) * 0.85);
                return Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _TrailPainter(fx, nx, done, i == m.stages - 1))),
                  Positioned(
                    left: fx * w - 38,
                    top: 8,
                    child: GestureDetector(
                      onTap: un
                          ? () {
                              Audio.I.sfx('click');
                              _start(stage);
                            }
                          : () => Audio.I.sfx('denied'),
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: boss ? BoxShape.rectangle : BoxShape.circle,
                          borderRadius: boss ? BorderRadius.circular(10) : null,
                          color: KJ.black,
                          border: Border.all(color: done ? KJ.gold : (un ? KJ.lime : KJ.dark(KJ.maroon, 0.2)), width: 3),
                          boxShadow: un && !done ? [BoxShadow(color: KJ.lime.withOpacity(0.5), blurRadius: 14)] : const [],
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('$stage', style: KJ.t(20, color: un ? KJ.gold : KJ.dark(KJ.gold, 0.7))),
                          Text(objectiveName(stage, boss), style: KJ.t(9, color: un ? KJ.lime : KJ.dark(KJ.lime, 0.7), ls: 0.5)),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            for (int s = 0; s < 3; s++) Icon(Icons.star, size: 11, color: s < stars ? KJ.gold : KJ.dark(KJ.gold, 0.8)),
                          ]),
                        ]),
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        );
      }),
    );
  }
}

class _TrailPainter extends CustomPainter {
  final double a, b;
  final bool done, last;
  _TrailPainter(this.a, this.b, this.done, this.last);
  @override
  void paint(Canvas c, Size s) {
    if (last) return;
    final Path p = Path()
      ..moveTo(a * s.width, 46)
      ..cubicTo(a * s.width, s.height, b * s.width, s.height * 0.9, b * s.width, s.height + 46);
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = done ? 5 : 3
          ..color = done ? KJ.gold : KJ.gold.withOpacity(0.25));
  }

  @override
  bool shouldRepaint(covariant _TrailPainter old) => old.done != done;
}
