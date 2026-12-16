import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../data/enemies.dart';

const String kTitle = 'Kikai Jugeki 2';
const String kSubtitle = 'MACHINE GUNFIRE  -  SEOUL PROTOCOL';

// ===================================================================
// Responsive metrics (landscape phones, tablets, resizable desktop)
// ===================================================================
class Rs {
  final Size size;
  final double u;
  const Rs._(this.size, this.u);

  factory Rs.of(BuildContext c) {
    final Size s = MediaQuery.sizeOf(c);
    final double k = math.min(s.width / 960.0, s.height / 540.0);
    return Rs._(s, k.clamp(0.7, 1.45).toDouble());
  }

  bool get compact => size.height < 430 || size.width < 720;
  bool get wide => size.width >= 900;
  double get pad => compact ? 8.0 : 14.0;
  double get gap => compact ? 8.0 : 12.0;
}

// ===================================================================
// Dancheong (traditional Korean temple paint) band
// ===================================================================
class DancheongBar extends StatelessWidget {
  final double height;
  const DancheongBar({super.key, this.height = 10});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _DancheongPainter()),
      );
}

class _DancheongPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = KJ.black);
    final Paint p = Paint();
    const List<Color> cols = [KJ.maroon, KJ.gold, KJ.lime, KJ.maroon];
    final double w = s.height * 2;
    int i = 0;
    for (double x = 0; x < s.width; x += w) {
      p.color = cols[i % 4];
      final Path path = Path()
        ..moveTo(x, s.height)
        ..lineTo(x + w / 2, 1)
        ..lineTo(x + w, s.height)
        ..close();
      c.drawPath(path, p);
      // tiny gold jewel inside every triangle
      c.drawCircle(Offset(x + w / 2, s.height * 0.68), math.max(0.8, s.height * 0.1), Paint()..color = KJ.black.withOpacity(0.55));
      i++;
    }
    c.drawRect(Rect.fromLTWH(0, s.height - 2, s.width, 2), Paint()..color = KJ.gold);
    c.drawRect(Rect.fromLTWH(0, 0, s.width, 1), Paint()..color = KJ.gold.withOpacity(0.7));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ===================================================================
// Backdrop: night sky, moon, layered mountains, lanterns, hanok roofs
// ===================================================================
class KBackdrop extends StatefulWidget {
  final Widget child;
  const KBackdrop({super.key, required this.child});
  @override
  State<KBackdrop> createState() => _KBackdropState();
}

class _KBackdropState extends State<KBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 36))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (BuildContext ctx, Widget? w) => CustomPaint(painter: _BackPainter(_c.value)),
          ),
        ),
      ),
      Positioned.fill(child: widget.child),
    ]);
  }
}

class _BackPainter extends CustomPainter {
  final double t;
  _BackPainter(this.t);

  @override
  void paint(Canvas c, Size s) {
    final Rect r = Offset.zero & s;
    // sky
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.black, KJ.mix(KJ.black, KJ.maroon, 0.30), KJ.mix(KJ.black, KJ.maroon, 0.62)],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(r),
    );
    // stars
    final Paint sp = Paint();
    for (int i = 0; i < 46; i++) {
      final double x = (math.sin(i * 78.233) * 43758.5453).abs() % 1.0 * s.width;
      final double y = (math.sin(i * 12.9898) * 24634.6345).abs() % 1.0 * s.height * 0.55;
      final double tw = 0.25 + 0.5 * (0.5 + 0.5 * math.sin(t * math.pi * 2 * (1 + i % 3) + i));
      sp.color = (i % 4 == 0 ? KJ.lime : KJ.gold).withOpacity(tw * 0.6);
      c.drawCircle(Offset(x, y), 0.8 + (i % 3) * 0.5, sp);
    }
    // moon
    final Offset mc = Offset(s.width * 0.80, s.height * 0.21);
    final double mr = math.min(s.width, s.height) * 0.105;
    c.drawCircle(
      mc,
      mr * 3.4,
      Paint()
        ..shader = RadialGradient(colors: [KJ.gold.withOpacity(0.28), KJ.gold.withOpacity(0)]).createShader(Rect.fromCircle(center: mc, radius: mr * 3.4)),
    );
    c.drawCircle(mc, mr, Paint()..color = KJ.mix(KJ.gold, KJ.black, 0.12));
    c.drawCircle(
        mc,
        mr * 1.18,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = KJ.gold.withOpacity(0.55));
    c.drawCircle(
        mc,
        mr * 1.38,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = KJ.gold.withOpacity(0.25));
    // mountains (3 parallax layers, seamless drift)
    for (int L = 0; L < 3; L++) {
      final double base = s.height * (0.66 + L * 0.085);
      final double amp = s.height * (0.13 - L * 0.025);
      final Path m = Path()..moveTo(0, s.height);
      for (double x = 0; x <= s.width + 8; x += 8) {
        final double u = x / s.width * math.pi * 2;
        final double ph = t * math.pi * 2 * (L + 1);
        final double y = base -
            amp * (0.55 + 0.45 * math.sin(u * (1.3 + L * 0.5) + ph + L * 1.7)) -
            amp * 0.35 * math.sin(u * (3.1 + L) - ph * 0.5);
        m.lineTo(x, y);
      }
      m.lineTo(s.width, s.height);
      m.close();
      c.drawPath(m, Paint()..color = KJ.mix(KJ.black, KJ.maroon, 0.20 + L * 0.17));
      c.drawPath(
          m,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = KJ.gold.withOpacity(0.10 + 0.04 * L));
    }
    // lanterns
    final Paint lp = Paint();
    for (int i = 0; i < 16; i++) {
      final int m = 1 + i % 2;
      final double ph = (t * m + i * 0.0625) % 1.0;
      final double x = (math.sin(i * 45.164) * 9999.3).abs() % 1.0 * s.width + math.sin(t * math.pi * 2 * m + i) * 14;
      final double y = s.height * (1.04 - ph * 1.12);
      final double a = math.sin(ph * math.pi).clamp(0.0, 1.0).toDouble();
      final Color lc = i % 5 == 0 ? KJ.lime : KJ.gold;
      lp.color = lc.withOpacity(0.30 * a);
      c.drawCircle(Offset(x, y), 16, lp..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      lp.maskFilter = null;
      lp.color = lc.withOpacity(0.85 * a);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 7, height: 10), const Radius.circular(3)), lp);
      lp.color = KJ.maroon.withOpacity(0.9 * a);
      c.drawRect(Rect.fromCenter(center: Offset(x, y - 6), width: 5, height: 1.6), lp);
    }
    // hanok roof line
    final double by = s.height * 0.955;
    final Path roof = Path()..moveTo(0, s.height);
    for (double x = 0; x <= s.width + 6; x += 6) {
      final double k = (math.sin(x / 70 * math.pi)).abs();
      roof.lineTo(x, by - math.pow(k, 0.55).toDouble() * 11);
    }
    roof.lineTo(s.width, s.height);
    roof.close();
    c.drawPath(roof, Paint()..color = KJ.mix(KJ.black, KJ.maroon, 0.55));
    c.drawPath(
        roof,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = KJ.gold.withOpacity(0.35));
    // vignette
    c.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          radius: 1.0,
          colors: [KJ.black.withOpacity(0), KJ.black.withOpacity(0.7)],
          stops: const [0.6, 1.0],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant _BackPainter old) => old.t != t;
}

// ===================================================================
// Buttons: lacquered plaques with gold double frame and corner studs
// ===================================================================
class KButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool selected;
  final bool dense;
  final double? width;
  final double fontSize;
  final IconData? icon;
  final Color? color;
  const KButton(this.label,
      {super.key, this.onTap, this.primary = false, this.selected = false, this.dense = false, this.width, this.fontSize = 18, this.icon, this.color});
  @override
  State<KButton> createState() => _KButtonState();
}

class _KButtonState extends State<KButton> {
  bool hover = false;
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    final bool en = widget.onTap != null;
    final Color base = widget.color ?? (widget.primary ? KJ.gold : KJ.lime);
    final Color tc = base == KJ.maroon ? KJ.gold : base;
    final double fs = widget.fontSize * rs.u.clamp(0.8, 1.15).toDouble();
    final double vp = widget.dense ? 6.0 : (rs.compact ? 9.0 : 12.0);
    final double hp = widget.dense ? 12.0 : (rs.compact ? 16.0 : 22.0);
    final Color textCol = en ? tc : KJ.dark(tc, 0.6);
    return MouseRegion(
      cursor: en ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        if (en) Audio.I.sfx('hover');
        setState(() => hover = true);
      },
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: en
            ? () {
                Audio.I.sfx('click');
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: down ? 0.96 : (hover && en ? 1.03 : 1.0),
          duration: const Duration(milliseconds: 110),
          child: SizedBox(
            width: widget.width,
            child: CustomPaint(
              painter: _PlaquePainter(base, hover && en, en, widget.selected),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: hp, vertical: vp),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) Icon(widget.icon, color: textCol, size: fs + 2),
                    if (widget.icon != null && widget.label.isNotEmpty) const SizedBox(width: 8),
                    if (widget.label.isNotEmpty)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(widget.label, maxLines: 1, textAlign: TextAlign.center, style: KJ.t(fs, color: textCol)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaquePainter extends CustomPainter {
  final Color base;
  final bool hover, enabled, selected;
  _PlaquePainter(this.base, this.hover, this.enabled, this.selected);

  @override
  void paint(Canvas c, Size s) {
    if (s.width < 8 || s.height < 8) return;
    final Color edge = enabled ? (selected ? KJ.gold : base) : KJ.dark(base, 0.6);
    final RRect rr = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10));
    // lacquer body
    c.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.mix(KJ.black, KJ.maroon, hover ? 0.78 : (selected ? 0.7 : 0.5)), KJ.mix(KJ.black, KJ.maroon, 0.12)],
        ).createShader(Offset.zero & s),
    );
    c.drawRRect(rr, Paint()..color = base.withOpacity(hover ? 0.20 : (selected ? 0.16 : 0.07)));
    // sheen
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(3, 3, s.width - 6, s.height * 0.42), const Radius.circular(8)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.gold.withOpacity(hover ? 0.20 : 0.10), KJ.gold.withOpacity(0)],
        ).createShader(Rect.fromLTWH(0, 0, s.width, s.height * 0.5)),
    );
    if (hover || selected) {
      c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = edge.withOpacity(0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = edge,
    );
    c.drawRRect(
      rr.deflate(4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge.withOpacity(0.35),
    );
    // corner studs
    final Paint st = Paint()..color = edge;
    const double o = 8;
    for (final Offset p in [Offset(o, o), Offset(s.width - o, o), Offset(o, s.height - o), Offset(s.width - o, s.height - o)]) {
      c.drawCircle(p, 1.6, st);
    }
  }

  @override
  bool shouldRepaint(covariant _PlaquePainter old) =>
      old.base != base || old.hover != hover || old.enabled != enabled || old.selected != selected;
}

// ===================================================================
// Panels
// ===================================================================
class KPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color border;
  final String? title;
  const KPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.border = KJ.gold, this.title});

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    final Widget body = title == null
        ? child
        : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            KSectionTitle(title!, color: border == KJ.maroon ? KJ.gold : border),
            SizedBox(height: rs.compact ? 6 : 10),
            Flexible(child: child),
          ]);
    return CustomPaint(
      foregroundPainter: _OrnamentPainter(border),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [KJ.black.withOpacity(0.86), KJ.mix(KJ.black, KJ.maroon, 0.22).withOpacity(0.9)],
          ),
          border: Border.all(color: border, width: 2),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [BoxShadow(color: border.withOpacity(0.18), blurRadius: 14)],
        ),
        padding: const EdgeInsets.all(3),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: border.withOpacity(0.32), width: 1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const DancheongBar(height: 6),
              Flexible(child: Padding(padding: padding, child: body)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  final Color color;
  _OrnamentPainter(this.color);
  @override
  void paint(Canvas c, Size s) {
    if (s.width < 60 || s.height < 60) return;
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = KJ.gold;
    const double l = 16;
    const double o = 6;
    // bottom corners get curled brackets (top corners are covered by the dancheong band)
    final Path bl = Path()
      ..moveTo(o, s.height - o - l)
      ..lineTo(o, s.height - o - 4)
      ..quadraticBezierTo(o, s.height - o, o + 4, s.height - o)
      ..lineTo(o + l, s.height - o);
    final Path br = Path()
      ..moveTo(s.width - o, s.height - o - l)
      ..lineTo(s.width - o, s.height - o - 4)
      ..quadraticBezierTo(s.width - o, s.height - o, s.width - o - 4, s.height - o)
      ..lineTo(s.width - o - l, s.height - o);
    c.drawPath(bl, p);
    c.drawPath(br, p);
    final Paint d = Paint()..color = color == KJ.gold ? KJ.lime : KJ.gold;
    c.drawCircle(Offset(o + 7, s.height - o - 7), 1.8, d);
    c.drawCircle(Offset(s.width - o - 7, s.height - o - 7), 1.8, d);
  }

  @override
  bool shouldRepaint(covariant _OrnamentPainter old) => old.color != color;
}

/// Section heading: gold lozenge, text, fading rule.
class KSectionTitle extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  const KSectionTitle(this.text, {super.key, this.color = KJ.gold, this.size = 17});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Transform.rotate(angle: math.pi / 4, child: Container(width: 8, height: 8, color: color)),
      const SizedBox(width: 9),
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(size, color: color, ls: 1.6))),
      const SizedBox(width: 10),
      Expanded(
        child: Container(
          height: 1.5,
          decoration: BoxDecoration(gradient: LinearGradient(colors: [color.withOpacity(0.8), color.withOpacity(0)])),
        ),
      ),
    ]);
  }
}

class KChip extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  const KChip(this.text, {super.key, this.color = KJ.lime, this.size = 11});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: KJ.mix(KJ.black, color == KJ.maroon ? KJ.gold : color, 0.14),
        border: Border.all(color: color == KJ.maroon ? KJ.gold : color, width: 1.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: KJ.t(size, color: color == KJ.maroon ? KJ.gold : color, ls: 0.8)),
    );
  }
}

/// Rounded progress bar in a gold frame.
class KjBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const KjBar(this.value, {super.key, this.color = KJ.lime, this.height = 10});
  @override
  Widget build(BuildContext context) {
    final double v = value.clamp(0.0, 1.0).toDouble();
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: KJ.mix(KJ.black, KJ.maroon, 0.55),
        border: Border.all(color: KJ.gold.withOpacity(0.85), width: 1.2),
        borderRadius: BorderRadius.circular(height),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [KJ.mix(color, KJ.gold, 0.35), color, KJ.dark(color, 0.35)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration kjInput(String label) => InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: KJ.black.withOpacity(0.55),
      counterText: '',
      labelStyle: KJ.t(12, color: KJ.lime),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: KJ.gold, width: 1.6)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: KJ.lime, width: 2)),
    );

/// TabBar styled like painted wooden tabs. Needs a DefaultTabController above it.
Widget kjTabBar(List<String> labels, {bool scroll = false, VoidCallback? onTap}) {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: KJ.black.withOpacity(0.55),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: KJ.gold.withOpacity(0.7), width: 1.5),
    ),
    child: TabBar(
      isScrollable: scroll,
      tabAlignment: scroll ? TabAlignment.start : null,
      splashFactory: NoSplash.splashFactory,
      dividerColor: KJ.black.withOpacity(0),
      indicatorSize: TabBarIndicatorSize.tab,
      indicatorPadding: const EdgeInsets.all(3),
      indicator: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.mix(KJ.black, KJ.maroon, 0.9), KJ.mix(KJ.black, KJ.maroon, 0.45)],
        ),
        border: Border.all(color: KJ.gold, width: 1.6),
      ),
      labelColor: KJ.gold,
      unselectedLabelColor: KJ.lime,
      labelStyle: KJ.t(13, ls: 1),
      unselectedLabelStyle: KJ.t(13, color: KJ.lime, ls: 1),
      onTap: (_) {
        Audio.I.sfx('click');
        if (onTap != null) onTap();
      },
      tabs: [for (final String l in labels) Tab(height: 38, text: l)],
    ),
  );
}

// ===================================================================
// Scaffold
// ===================================================================
class KScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> actions;
  final VoidCallback? onBack;
  const KScaffold({super.key, required this.title, required this.child, this.actions = const [], this.onBack});
  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    return Scaffold(
      backgroundColor: KJ.black,
      body: KBackdrop(
        child: SafeArea(
          child: Column(children: [
            DancheongBar(height: rs.compact ? 8 : 12),
            Padding(
              padding: EdgeInsets.fromLTRB(rs.pad, rs.compact ? 6 : 10, rs.pad, 6),
              child: Row(children: [
                KButton(rs.compact ? '' : 'BACK', icon: Icons.arrow_back, dense: true, fontSize: 14, onTap: onBack ?? () {
                  Audio.I.sfx('back');
                  Navigator.of(context).maybePop();
                }),
                SizedBox(width: rs.gap + 2),
                Transform.rotate(angle: math.pi / 4, child: Container(width: 9, height: 9, color: KJ.gold)),
                const SizedBox(width: 10),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, maxLines: 1, style: KJ.t(rs.compact ? 20 : 28, ls: rs.compact ? 2 : 3).copyWith(shadows: [Shadow(color: KJ.maroon, blurRadius: 14), const Shadow(color: KJ.black, blurRadius: 3, offset: Offset(2, 3))])),
                  ),
                ),
                for (final Widget a in actions) Padding(padding: const EdgeInsets.only(left: 8), child: a),
              ]),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: rs.pad),
              child: Container(
                height: 2,
                decoration: BoxDecoration(gradient: LinearGradient(colors: [KJ.gold, KJ.gold.withOpacity(0.5), KJ.gold.withOpacity(0)])),
              ),
            ),
            Expanded(child: child),
          ]),
        ),
      ),
    );
  }
}

// ===================================================================
// Dialogs / toast
// ===================================================================
class _DiffCard extends StatefulWidget {
  final int index;
  final Diff diff;
  final double width;
  final VoidCallback onTap;
  const _DiffCard({required this.index, required this.diff, required this.width, required this.onTap});
  @override
  State<_DiffCard> createState() => _DiffCardState();
}

class _DiffCardState extends State<_DiffCard> {
  bool hover = false;

  Widget _row(String a, String b, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(children: [
          Expanded(child: Text(a, style: KJ.t(10, color: KJ.lime, w: FontWeight.w600, ls: 0.6))),
          Text(b, style: KJ.t(12, color: c, ls: 0.3)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final int i = widget.index;
    final Diff d = widget.diff;
    final Color col = i == 3 ? KJ.maroon : (i == 1 ? KJ.gold : (i == 2 ? KJ.gold : KJ.lime));
    final Color tc = col == KJ.maroon ? KJ.gold : col;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Audio.I.sfx('click');
          widget.onTap();
        },
        child: AnimatedScale(
          scale: hover ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: Container(
            width: widget.width,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [KJ.mix(KJ.black, KJ.maroon, hover ? 0.85 : 0.5), KJ.black],
              ),
              border: Border.all(color: col == KJ.maroon ? KJ.gold : col, width: 2),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(color: tc.withOpacity(hover ? 0.5 : 0.18), blurRadius: hover ? 18 : 8)],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(d.name.toUpperCase(), style: KJ.t(17, color: tc, ls: 2))),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (int k = 0; k < kDiffs.length; k++)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: k <= i ? tc : tc.withOpacity(0.2)),
                  ),
              ]),
              const SizedBox(height: 8),
              _row('ENEMY HP', 'x${d.hp}', KJ.gold),
              _row('ENEMY DMG', 'x${d.dmg}', KJ.gold),
              _row('VISION', 'x${d.vis}', KJ.gold),
              _row('SQUADS', 'x${d.count}', KJ.gold),
              _row('REWARD', 'x${d.reward}', KJ.lime),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<int?> pickDifficulty(BuildContext context, String title) {
  return showDialog<int>(
    context: context,
    barrierColor: KJ.black.withOpacity(0.78),
    builder: (BuildContext ctx) {
      final Rs rs = Rs.of(ctx);
      final double maxW = math.min(820.0, rs.size.width - 24);
      final int cols = maxW >= 640 ? 4 : 2;
      const double sp = 10;
      final double inner = maxW - 40;
      final double cw = (inner - sp * (cols - 1)) / cols;
      return Dialog(
        backgroundColor: KJ.black.withOpacity(0),
        elevation: 0,
        insetPadding: EdgeInsets.symmetric(horizontal: rs.pad, vertical: rs.compact ? 6 : 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: KPanel(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: KJ.t(rs.compact ? 17 : 21), textAlign: TextAlign.center),
                const SizedBox(height: 2),
                Text('SELECT DIFFICULTY', style: KJ.t(12, color: KJ.lime, ls: 3)),
                SizedBox(height: rs.compact ? 8 : 14),
                Wrap(
                  spacing: sp,
                  runSpacing: sp,
                  alignment: WrapAlignment.center,
                  children: [
                    for (int i = 0; i < kDiffs.length; i++)
                      _DiffCard(index: i, diff: kDiffs[i], width: cw, onTap: () => Navigator.of(ctx).pop(i)),
                  ],
                ),
                SizedBox(height: rs.compact ? 8 : 14),
                KButton('CANCEL', dense: true, fontSize: 14, onTap: () {
                  Audio.I.sfx('back');
                  Navigator.of(ctx).pop();
                }),
              ]),
            ),
          ),
        ),
      );
    },
  );
}

void toast(BuildContext context, String s, {Color c = KJ.gold}) {
  final double w = MediaQuery.sizeOf(context).width;
  final double side = math.max(12.0, (w - 520) / 2);
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    backgroundColor: KJ.black,
    behavior: SnackBarBehavior.floating,
    elevation: 0,
    margin: EdgeInsets.fromLTRB(side, 0, side, 14),
    shape: RoundedRectangleBorder(side: BorderSide(color: c == KJ.maroon ? KJ.gold : c, width: 2), borderRadius: BorderRadius.circular(10)),
    duration: const Duration(seconds: 2),
    content: Row(children: [
      Icon(c == KJ.maroon ? Icons.error_outline : Icons.info_outline, color: c == KJ.maroon ? KJ.gold : c, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(s, style: KJ.t(14, color: c == KJ.maroon ? KJ.gold : c))),
    ]),
  ));
}
