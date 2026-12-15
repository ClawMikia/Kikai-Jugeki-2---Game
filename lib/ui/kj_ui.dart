import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../data/enemies.dart';

const String kTitle = 'Kikai Jugeki 2';
const String kSubtitle = 'MACHINE GUNFIRE  -  SEOUL PROTOCOL';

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
    final Paint p = Paint();
    const List<Color> cols = [KJ.maroon, KJ.gold, KJ.lime, KJ.black];
    final double w = s.height * 2;
    int i = 0;
    for (double x = 0; x < s.width; x += w) {
      p.color = cols[i % 4];
      final Path path = Path()
        ..moveTo(x, s.height)
        ..lineTo(x + w / 2, 0)
        ..lineTo(x + w, s.height)
        ..close();
      c.drawPath(path, p);
      i++;
    }
    c.drawRect(Rect.fromLTWH(0, s.height - 2, s.width, 2), Paint()..color = KJ.gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class KBackdrop extends StatefulWidget {
  final Widget child;
  const KBackdrop({super.key, required this.child});
  @override
  State<KBackdrop> createState() => _KBackdropState();
}

class _KBackdropState extends State<KBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: AnimatedBuilder(
          animation: _c,
          builder: (BuildContext ctx, Widget? w) => CustomPaint(painter: _BackPainter(_c.value)),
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
    c.drawRect(Offset.zero & s, Paint()..color = KJ.black);
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.3),
            radius: 1.1,
            colors: [KJ.mix(KJ.black, KJ.maroon, 0.35), KJ.black],
          ).createShader(Offset.zero & s));
    final Paint line = Paint()
      ..color = KJ.lime.withOpacity(0.07)
      ..strokeWidth = 1;
    const double g = 48;
    final double off = (t * g * 4) % g;
    for (double x = -g + off; x < s.width; x += g) {
      c.drawLine(Offset(x, 0), Offset(x, s.height), line);
    }
    for (double y = -g + off; y < s.height; y += g) {
      c.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
    final Paint dot = Paint();
    for (int i = 0; i < 40; i++) {
      final double ph = (t * (0.5 + (i % 5) * 0.2) + i * 0.137) % 1.0;
      final double x = (i * 97.0 % s.width);
      final double y = s.height * (1 - ph);
      dot.color = (i % 2 == 0 ? KJ.gold : KJ.lime).withOpacity(0.5 * (1 - ph));
      c.drawCircle(Offset(x, y), 1.5 + (i % 3), dot);
    }
    // faint hanok roof silhouette
    final Path roof = Path();
    final double by = s.height * 0.92;
    roof.moveTo(0, s.height);
    for (double x = 0; x <= s.width; x += 12) {
      roof.lineTo(x, by - math.sin(x / s.width * math.pi * 6) * 6 - 6);
    }
    roof.lineTo(s.width, s.height);
    roof.close();
    c.drawPath(roof, Paint()..color = KJ.mix(KJ.black, KJ.maroon, 0.4));
  }

  @override
  bool shouldRepaint(covariant _BackPainter old) => true;
}

class KButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final double? width;
  final double fontSize;
  final IconData? icon;
  final Color? color;
  const KButton(this.label, {super.key, this.onTap, this.primary = false, this.width, this.fontSize = 18, this.icon, this.color});
  @override
  State<KButton> createState() => _KButtonState();
}

class _KButtonState extends State<KButton> {
  bool hover = false;
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final bool en = widget.onTap != null;
    final Color base = widget.color ?? (widget.primary ? KJ.gold : KJ.lime);
    return MouseRegion(
      cursor: en ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        if (en) Audio.I.sfx('hover');
        setState(() => hover = true);
      },
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: en
            ? () {
                Audio.I.sfx('click');
                widget.onTap!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: widget.width,
          transform: Matrix4.identity()..scale(down ? 0.97 : (hover ? 1.03 : 1.0)),
          transformAlignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          decoration: BoxDecoration(
            color: hover ? base.withOpacity(0.22) : KJ.black.withOpacity(0.78),
            border: Border.all(color: en ? base : KJ.dark(base, 0.6), width: 2),
            borderRadius: BorderRadius.circular(4),
            boxShadow: hover && en ? [BoxShadow(color: base.withOpacity(0.5), blurRadius: 16)] : const [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[Icon(widget.icon, color: en ? base : KJ.dark(base, 0.6), size: widget.fontSize + 2), const SizedBox(width: 8)],
              Flexible(
                child: Text(widget.label,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: KJ.t(widget.fontSize, color: en ? base : KJ.dark(base, 0.6))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class KPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color border;
  const KPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.border = KJ.gold});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: KJ.black.withOpacity(0.82),
        border: Border.all(color: border, width: 2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const DancheongBar(height: 6),
        Flexible(child: Padding(padding: padding, child: child)),
      ]),
    );
  }
}

class KScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> actions;
  final VoidCallback? onBack;
  const KScaffold({super.key, required this.title, required this.child, this.actions = const [], this.onBack});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KJ.black,
      body: KBackdrop(
        child: SafeArea(
          child: Column(children: [
            const DancheongBar(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(children: [
                KButton('BACK', icon: Icons.arrow_back, fontSize: 14, onTap: onBack ?? () {
                  Audio.I.sfx('back');
                  Navigator.of(context).maybePop();
                }),
                const SizedBox(width: 14),
                Expanded(child: Text(title, style: KJ.t(26), overflow: TextOverflow.ellipsis)),
                ...actions,
              ]),
            ),
            Expanded(child: child),
          ]),
        ),
      ),
    );
  }
}

Future<int?> pickDifficulty(BuildContext context, String title) {
  return showDialog<int>(
    context: context,
    builder: (BuildContext ctx) => Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: KPanel(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: KJ.t(20), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text('SELECT DIFFICULTY', style: KJ.t(14, color: KJ.lime)),
            const SizedBox(height: 12),
            for (int i = 0; i < kDiffs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: KButton(
                  '${kDiffs[i].name.toUpperCase()}   x${kDiffs[i].reward} reward',
                  width: 380,
                  primary: i == 1,
                  color: i == 3 ? KJ.maroon : null,
                  onTap: () => Navigator.of(ctx).pop(i),
                ),
              ),
            KButton('CANCEL', fontSize: 14, onTap: () {
              Audio.I.sfx('back');
              Navigator.of(ctx).pop();
            }),
          ]),
        ),
      ),
    ),
  );
}

void toast(BuildContext context, String s, {Color c = KJ.gold}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    backgroundColor: KJ.black,
    shape: RoundedRectangleBorder(side: BorderSide(color: c, width: 2), borderRadius: BorderRadius.circular(4)),
    duration: const Duration(seconds: 2),
    content: Text(s, style: KJ.t(15, color: c)),
  ));
}
