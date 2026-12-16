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
    final double hit = math.max(26.0, math.min(s.width, s.height) / 55 * 2.6);
    double bd = hit;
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
    int stars = 0;
    for (int st = 1; st <= m.stages; st++) {
      stars += Save.I.starsOf(selected, st);
    }
    return KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            KChip('CHAPTER ${selected + 1} / ${Maps.all.length}', color: KJ.lime, size: 11),
            const Spacer(),
            if (!un) const Icon(Icons.lock, color: KJ.gold, size: 18),
          ]),
          const SizedBox(height: 8),
          Text(m.name.toUpperCase(), style: KJ.t(22)),
          Text(m.region.toUpperCase(), style: KJ.t(13, color: KJ.lime, ls: 2)),
          const SizedBox(height: 8),
          Text(m.blurb, style: KJ.t(13, w: FontWeight.w500, ls: 0.3)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text('${m.stages} STAGES   -   $cl CLEARED', style: KJ.t(13))),
          ]),
          const SizedBox(height: 6),
          KjBar(cl / m.stages, color: KJ.gold, height: 10),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.star, color: KJ.gold, size: 16),
            const SizedBox(width: 6),
            Text('$stars / ${m.stages * 3} STARS', style: KJ.t(12, color: KJ.gold)),
          ]),
          const SizedBox(height: 14),
          KButton(un ? (cl >= m.stages ? 'REPLAY STAGES' : 'ENTER MAP') : 'LOCKED', icon: un ? Icons.login : Icons.lock, primary: true, width: double.infinity, fontSize: 16, onTap: un ? _enter : null),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    return KScaffold(
      title: 'CAMPAIGN  -  SEOUL PROTOCOL',
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        final bool wide = bc.maxWidth > 640;
        final Widget map = Padding(
          padding: EdgeInsets.all(rs.pad),
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.78,
              child: LayoutBuilder(builder: (BuildContext c2, BoxConstraints b2) {
                final Size s = Size(b2.maxWidth, b2.maxHeight);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(border: Border.all(color: KJ.gold, width: 2), borderRadius: BorderRadius.circular(8)),
                    child: GestureDetector(
                      onTapDown: (TapDownDetails d) => _tap(d.localPosition, s),
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (BuildContext c3, Widget? w) => CustomPaint(
                          size: s,
                          painter: _WorldMapPainter(selected, Save.I.cleared, _c.value),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        );
        if (wide) {
          final double iw = (bc.maxWidth * 0.34).clamp(280.0, 380.0).toDouble();
          return Row(children: [
            Expanded(child: map),
            SizedBox(width: iw, child: Padding(padding: EdgeInsets.fromLTRB(0, rs.pad, rs.pad, rs.pad), child: _info())),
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
    final double k = math.min(s.width, s.height) / 520;
    // sea
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.mix(KJ.black, KJ.maroon, 0.10), KJ.mix(KJ.black, KJ.maroon, 0.32)],
        ).createShader(r),
    );
    final Paint grid = Paint()
      ..color = KJ.lime.withOpacity(0.07)
      ..strokeWidth = 1;
    for (double x = 0; x < s.width; x += 30) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), grid);
    }
    for (double y = 0; y < s.height; y += 30) {
      c.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    // sea waves
    final Paint wv = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = KJ.gold.withOpacity(0.12);
    for (int i = 0; i < 18; i++) {
      final double wx = (math.sin(i * 31.7) * 9999).abs() % 1.0 * s.width;
      final double wy = (math.sin(i * 7.3) * 7777).abs() % 1.0 * s.height;
      final double off = math.sin(t * math.pi * 2 + i) * 3;
      final Path p = Path()
        ..moveTo(wx, wy + off)
        ..quadraticBezierTo(wx + 8, wy - 5 + off, wx + 16, wy + off)
        ..quadraticBezierTo(wx + 24, wy + 5 + off, wx + 32, wy + off);
      c.drawPath(p, wv);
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
    c.drawPath(
        land,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = KJ.gold.withOpacity(0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    c.drawPath(
      land,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.mix(KJ.black, KJ.lime, 0.20), KJ.mix(KJ.black, KJ.lime, 0.10)],
        ).createShader(r),
    );
    // mountain ticks on land
    final Paint mt = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = KJ.lime.withOpacity(0.22);
    for (int i = 0; i < 26; i++) {
      final Offset p = Offset((0.30 + (math.sin(i * 17.3) * 5000).abs() % 1.0 * 0.45) * s.width, (0.12 + (math.sin(i * 5.1) * 3000).abs() % 1.0 * 0.74) * s.height);
      if (!land.contains(p)) continue;
      c.drawPath(
          Path()
            ..moveTo(p.dx - 5 * k, p.dy + 3 * k)
            ..lineTo(p.dx, p.dy - 4 * k)
            ..lineTo(p.dx + 5 * k, p.dy + 3 * k),
          mt);
    }
    c.drawPath(
        land,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = KJ.gold);
    // DMZ
    final Paint dmz = Paint()
      ..color = KJ.maroon
      ..strokeWidth = 2.4;
    for (double x = 0.28 * s.width; x < 0.62 * s.width; x += 14) {
      c.drawLine(Offset(x, 0.09 * s.height), Offset(x + 7, 0.09 * s.height), dmz);
    }
    // path
    for (int i = 0; i < Maps.all.length - 1; i++) {
      final MapDef a = Maps.all[i], b = Maps.all[i + 1];
      final bool done = cleared[i] >= a.stages;
      final Offset pa = Offset(a.nx * s.width, a.ny * s.height);
      final Offset pb = Offset(b.nx * s.width, b.ny * s.height);
      if (done) {
        c.drawLine(
            pa,
            pb,
            Paint()
              ..strokeWidth = 5
              ..color = KJ.gold.withOpacity(0.35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        c.drawLine(
            pa,
            pb,
            Paint()
              ..strokeWidth = 2.6
              ..color = KJ.gold);
      } else {
        // dotted
        final double len = (pb - pa).distance;
        final Offset dir = (pb - pa) / (len == 0 ? 1 : len);
        for (double d = 0; d < len; d += 6) {
          c.drawCircle(pa + dir * d, 0.9, Paint()..color = KJ.gold.withOpacity(0.28));
        }
      }
    }
    // nodes
    final double nr = (math.min(s.width, s.height) / 55).clamp(6.0, 12.0).toDouble();
    for (final MapDef m in Maps.all) {
      final Offset o = Offset(m.nx * s.width, m.ny * s.height);
      final bool un = m.index == 0 || cleared[m.index - 1] >= Maps.all[m.index - 1].stages;
      final bool done = cleared[m.index] >= m.stages;
      final bool sel = m.index == selected;
      final Color col = done ? KJ.gold : (un ? KJ.lime : KJ.dark(KJ.maroon, 0.2));
      if (un && !done) {
        c.drawCircle(o, nr + 4 + 4 * math.sin(t * 2 * math.pi), Paint()..color = KJ.lime.withOpacity(0.25));
      }
      c.drawCircle(o, nr, Paint()..color = KJ.black);
      c.drawCircle(
          o,
          nr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = col);
      c.drawCircle(o, nr * 0.42, Paint()..color = col);
      if (sel) {
        c.drawCircle(
            o,
            nr + 7,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = KJ.gold);
        final TextPainter tp = TextPainter(
          text: TextSpan(text: '${m.index + 1}. ${m.name}', style: KJ.t(12)),
          textDirection: TextDirection.ltr,
        )..layout();
        final double x = (o.dx - tp.width / 2).clamp(4.0, math.max(4.0, s.width - tp.width - 8)).toDouble();
        final double y = o.dy - nr - 14 - tp.height < 2 ? o.dy + nr + 12 : o.dy - nr - 14 - tp.height;
        final RRect lb = RRect.fromRectAndRadius(Rect.fromLTWH(x - 6, y - 3, tp.width + 12, tp.height + 6), const Radius.circular(5));
        c.drawRRect(lb, Paint()..color = KJ.black.withOpacity(0.9));
        c.drawRRect(
            lb,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = KJ.gold);
        tp.paint(c, Offset(x, y));
      }
    }
    // compass
    final Offset cc = Offset(s.width * 0.88, s.height * 0.88);
    final double cr = 16 * k.clamp(0.7, 1.3).toDouble();
    final Paint cp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = KJ.gold.withOpacity(0.7);
    c.drawCircle(cc, cr, cp);
    c.drawPath(
        Path()
          ..moveTo(cc.dx, cc.dy - cr * 1.25)
          ..lineTo(cc.dx + cr * 0.28, cc.dy)
          ..lineTo(cc.dx, cc.dy + cr * 0.6)
          ..lineTo(cc.dx - cr * 0.28, cc.dy)
          ..close(),
        Paint()..color = KJ.gold.withOpacity(0.7));
    final TextPainter nt = TextPainter(text: TextSpan(text: 'N', style: KJ.t(10 * k.clamp(0.8, 1.2).toDouble())), textDirection: TextDirection.ltr)..layout();
    nt.paint(c, Offset(cc.dx - nt.width / 2, cc.dy - cr * 1.25 - nt.height - 1));
  }

  @override
  bool shouldRepaint(covariant _WorldMapPainter old) => true;
}

// ===================================================================
// Stage trail
// ===================================================================
class StageTrailScreen extends StatefulWidget {
  final int mapIndex;
  const StageTrailScreen({super.key, required this.mapIndex});
  @override
  State<StageTrailScreen> createState() => _StageTrailScreenState();
}

class _StageTrailScreenState extends State<StageTrailScreen> {
  late final ScrollController _sc;
  double _rowH = 92;

  @override
  void initState() {
    super.initState();
    final int cl = Save.I.cleared[widget.mapIndex];
    final MapDef m = Maps.all[widget.mapIndex];
    final double off = (math.min(cl, m.stages - 1) * _rowH) - 140;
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

  Widget _side(MapDef m, int cl) {
    int stars = 0;
    for (int st = 1; st <= m.stages; st++) {
      stars += Save.I.starsOf(widget.mapIndex, st);
    }
    return KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          KChip('CHAPTER ${widget.mapIndex + 1}', color: KJ.lime),
          const SizedBox(height: 8),
          Text(m.name.toUpperCase(), style: KJ.t(21)),
          Text(m.region.toUpperCase(), style: KJ.t(12, color: KJ.lime, ls: 2)),
          const SizedBox(height: 8),
          Text(m.blurb, style: KJ.t(12.5, w: FontWeight.w500, ls: 0.3)),
          const SizedBox(height: 12),
          KjBar(cl / m.stages, color: KJ.gold, height: 10),
          const SizedBox(height: 6),
          Text('$cl / ${m.stages} CLEARED', style: KJ.t(12)),
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.star, color: KJ.gold, size: 15),
            const SizedBox(width: 6),
            Text('$stars / ${m.stages * 3} STARS', style: KJ.t(12, color: KJ.gold)),
          ]),
          const SizedBox(height: 12),
          Text('Tap a lit stage to deploy.', style: KJ.t(11, color: KJ.lime, w: FontWeight.w500, ls: 0.3)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    final MapDef m = Maps.all[widget.mapIndex];
    final int cl = Save.I.cleared[widget.mapIndex];
    _rowH = (92 * rs.u).clamp(78.0, 104.0).toDouble();
    final double ns = _rowH * 0.82;
    final double cy = 6 + ns / 2;
    return KScaffold(
      title: '${m.name.toUpperCase()}  (${m.region})',
      actions: [KChip('$cl / ${m.stages}', color: KJ.lime, size: 13)],
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        final bool side = bc.maxWidth >= 900;
        final double w = math.min(bc.maxWidth - (side ? 340 : 0), 560.0);
        final Widget trail = Center(
          child: SizedBox(
            width: w,
            child: ListView.builder(
              controller: _sc,
              itemCount: m.stages + 1,
              itemExtent: _rowH,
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
                final Color edge = done ? KJ.gold : (un ? KJ.lime : KJ.dark(KJ.maroon, 0.2));
                return Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _TrailPainter(fx, nx, done, i == m.stages - 1, cy))),
                  Positioned(
                    left: fx * w - ns / 2,
                    top: 6,
                    child: GestureDetector(
                      onTap: un
                          ? () {
                              Audio.I.sfx('click');
                              _start(stage);
                            }
                          : () => Audio.I.sfx('denied'),
                      child: Container(
                        width: ns,
                        height: ns,
                        decoration: BoxDecoration(
                          shape: boss ? BoxShape.rectangle : BoxShape.circle,
                          borderRadius: boss ? BorderRadius.circular(12) : null,
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [KJ.mix(KJ.black, KJ.maroon, un ? 0.7 : 0.3), KJ.black]),
                          border: Border.all(color: edge, width: 3),
                          boxShadow: un && !done ? [BoxShadow(color: KJ.lime.withOpacity(0.5), blurRadius: 14)] : (done ? [BoxShadow(color: KJ.gold.withOpacity(0.25), blurRadius: 10)] : const []),
                        ),
                        child: un
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Text('$stage', style: KJ.t(20)),
                                    Text(objectiveName(stage, boss), style: KJ.t(9, color: KJ.lime, ls: 0.5)),
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      for (int s = 0; s < 3; s++) Icon(Icons.star, size: 11, color: s < stars ? KJ.gold : KJ.dark(KJ.gold, 0.8)),
                                    ]),
                                  ]),
                                ),
                              )
                            : Icon(Icons.lock, color: KJ.gold.withOpacity(0.7), size: ns * 0.36),
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        );
        if (side) {
          return Row(children: [
            SizedBox(width: 340, child: Padding(padding: EdgeInsets.all(rs.pad), child: _side(m, cl))),
            Expanded(child: trail),
          ]);
        }
        return trail;
      }),
    );
  }
}

class _TrailPainter extends CustomPainter {
  final double a, b, cy;
  final bool done, last;
  _TrailPainter(this.a, this.b, this.done, this.last, this.cy);
  @override
  void paint(Canvas c, Size s) {
    if (last) return;
    final Path p = Path()
      ..moveTo(a * s.width, cy)
      ..cubicTo(a * s.width, s.height, b * s.width, s.height * 0.9, b * s.width, s.height + cy);
    if (done) {
      c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..color = KJ.gold.withOpacity(0.3)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = done ? 5 : 3
          ..color = done ? KJ.gold : KJ.gold.withOpacity(0.25));
  }

  @override
  bool shouldRepaint(covariant _TrailPainter old) => old.done != done || old.cy != cy || old.a != a;
}
