import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../game/robot_paint.dart';
import '../game/sim_types.dart';
import '../ui/kj_ui.dart';

class CharacterScreen extends StatefulWidget {
  const CharacterScreen({super.key});
  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen> {
  Widget _statLine(String a, String b) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: KJ.mix(KJ.black, KJ.maroon, 0.35),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: KJ.gold.withOpacity(0.35), width: 1),
        ),
        child: Row(children: [
          Expanded(child: Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(11, color: KJ.lime, w: FontWeight.w600, ls: 0.4))),
          const SizedBox(width: 6),
          Text(b, style: KJ.t(13, ls: 0.3)),
        ]),
      );

  Widget _loadoutLine(IconData ic, String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(ic, color: KJ.gold, size: 16),
          const SizedBox(width: 8),
          SizedBox(width: 74, child: Text(a, style: KJ.t(11, color: KJ.lime, w: FontWeight.w600, ls: 0.4))),
          Expanded(child: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(12, ls: 0.2))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    final Save s = Save.I;
    final PlayerE p = PlayerE(0, s.name, Loadout.fromSave());
    final int need = Save.xpNeed(s.level);

    final Widget stats = KPanel(
      title: 'UPGRADE STATS',
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            KChip('POINTS  ${s.points}', color: s.points > 0 ? KJ.gold : KJ.lime, size: 12),
            const SizedBox(width: 8),
            Expanded(child: Text('+3 per level', style: KJ.t(11, color: KJ.lime, w: FontWeight.w600))),
          ]),
          const SizedBox(height: 8),
          for (int i = 0; i < kStatNames.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(
                  width: 104,
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(kStatNames[i].toUpperCase(), style: KJ.t(13))),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    KjBar(s.stats[i] / 50, color: KJ.lime, height: 9),
                    const SizedBox(height: 2),
                    Text('${kStatDesc[i]}', maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(9, color: KJ.gold, w: FontWeight.w500, ls: 0.1)),
                  ]),
                ),
                const SizedBox(width: 8),
                SizedBox(width: 30, child: Text('${s.stats[i]}', textAlign: TextAlign.center, style: KJ.t(15, color: KJ.lime))),
                KButton('+', fontSize: 16, dense: true, onTap: s.points > 0 && s.stats[i] < 50
                    ? () {
                        if (s.upgradeStat(i)) {
                          Audio.I.sfx('buy');
                          setState(() {});
                        }
                      }
                    : null),
              ]),
            ),
        ]),
      ),
    );

    final List<List<String>> lines = [
      ['Max HP', '${p.maxHp.round()}'],
      ['Damage', 'x${p.dmgMul.toStringAsFixed(2)}'],
      ['Damage reduction', '${(p.armorRed * 100).round()}%'],
      ['Move speed', '${p.speed.round()}'],
      ['Crit chance', '${(p.crit * 100).toStringAsFixed(1)}%'],
      ['Cooldowns', 'x${p.cdMul.toStringAsFixed(2)}'],
      ['Detection range', 'x${p.stealthMul.toStringAsFixed(2)}'],
      ['Noise', 'x${p.noiseMul.toStringAsFixed(2)}'],
      ['Ammo capacity', 'x${p.ammoMul.toStringAsFixed(2)}'],
    ];

    final Widget sheet = KPanel(
      border: KJ.lime,
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Center(
            child: SizedBox(
              width: 210 * rs.u.clamp(0.8, 1.2).toDouble(),
              height: 160 * rs.u.clamp(0.8, 1.2).toDouble(),
              child: CustomPaint(painter: _PreviewPainter(p.camo)),
            ),
          ),
          Row(children: [
            Expanded(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(20))),
            KChip('LEVEL ${s.level}', color: KJ.gold, size: 12),
          ]),
          const SizedBox(height: 6),
          KjBar(s.xp / need, color: KJ.gold, height: 11),
          const SizedBox(height: 3),
          Text('XP ${s.xp} / $need', style: KJ.t(11, color: KJ.lime)),
          const SizedBox(height: 12),
          const KSectionTitle('COMBAT SHEET', color: KJ.lime, size: 13),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
            final int cols = bc.maxWidth >= 360 ? 2 : 1;
            const double gap = 6;
            final double w = (bc.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(spacing: gap, runSpacing: gap, children: [for (final List<String> l in lines) SizedBox(width: w, child: _statLine(l[0], l[1]))]);
          }),
          const SizedBox(height: 12),
          const KSectionTitle('LOADOUT', color: KJ.lime, size: 13),
          const SizedBox(height: 6),
          _loadoutLine(Icons.gps_fixed, 'RANGED', p.wpn.name),
          _loadoutLine(Icons.flash_on, 'MELEE', p.melee.name),
          _loadoutLine(Icons.sports_baseball, 'THROWABLE', p.thrown.name),
          _loadoutLine(Icons.devices_other, 'GADGET', p.gadget.name),
          _loadoutLine(Icons.auto_awesome, 'ABILITY', p.ability.name),
        ]),
      ),
    );

    return KScaffold(
      title: 'CHARACTER',
      actions: [KChip('${s.credits} CR', color: KJ.gold, size: 13)],
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        if (bc.maxWidth > 820) {
          return Padding(
            padding: EdgeInsets.all(rs.pad),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 5, child: stats),
              SizedBox(width: rs.gap),
              Expanded(flex: 4, child: sheet),
            ]),
          );
        }
        return SingleChildScrollView(padding: EdgeInsets.all(rs.pad), child: Column(children: [sheet, SizedBox(height: rs.gap), stats]));
      }),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  final int camo;
  _PreviewPainter(this.camo);
  @override
  void paint(Canvas c, Size s) {
    final List<Color> base = [KJ.lime, KJ.gold, KJ.maroon];
    final int k = camo % 3;
    final Offset ctr = Offset(s.width / 2, s.height / 2);
    // spotlight
    c.drawCircle(
      ctr,
      s.height * 0.62,
      Paint()
        ..shader = RadialGradient(colors: [KJ.gold.withOpacity(0.30), KJ.gold.withOpacity(0)]).createShader(Rect.fromCircle(center: ctr, radius: s.height * 0.62)),
    );
    // pedestal
    final Rect ped = Rect.fromCenter(center: Offset(ctr.dx, s.height * 0.88), width: s.width * 0.62, height: s.height * 0.16);
    c.drawOval(ped, Paint()..color = KJ.mix(KJ.black, KJ.maroon, 0.7));
    c.drawOval(
        ped,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = KJ.gold);
    c.drawOval(
        ped.deflate(8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = KJ.gold.withOpacity(0.4));
    c.save();
    c.translate(s.width / 2, s.height / 2 - s.height * 0.02);
    c.scale(3.2 * (s.height / 150).clamp(0.75, 1.25).toDouble());
    paintRobot(c, RobotLook(KJ.mix(KJ.black, base[k], 0.55), base[(k + 1) % 3], KJ.lime, 0, 1, 26), 0, 0, -1.2, shadow: false);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) => old.camo != camo;
}
