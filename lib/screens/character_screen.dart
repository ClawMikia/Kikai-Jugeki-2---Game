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
  @override
  Widget build(BuildContext context) {
    final Save s = Save.I;
    final PlayerE p = PlayerE(0, s.name, Loadout.fromSave());
    final int need = Save.xpNeed(s.level);
    final Widget stats = KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('UPGRADE STATS', style: KJ.t(18)),
          Text('POINTS AVAILABLE: ${s.points}   (+3 per level)', style: KJ.t(13, color: KJ.lime)),
          const SizedBox(height: 8),
          for (int i = 0; i < kStatNames.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(width: 110, child: Text(kStatNames[i].toUpperCase(), style: KJ.t(13))),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    LinearProgressIndicator(value: s.stats[i] / 50, color: KJ.lime, backgroundColor: KJ.maroon, minHeight: 8),
                    Text('${kStatDesc[i]}', style: KJ.t(9, color: KJ.gold, w: FontWeight.w500, ls: 0.1)),
                  ]),
                ),
                const SizedBox(width: 8),
                SizedBox(width: 32, child: Text('${s.stats[i]}', style: KJ.t(15, color: KJ.lime))),
                KButton('+', fontSize: 16, onTap: s.points > 0 && s.stats[i] < 50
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
    final Widget sheet = KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Center(
            child: SizedBox(
              width: 190,
              height: 150,
              child: CustomPaint(painter: _PreviewPainter(p.camo)),
            ),
          ),
          Text('${s.name}   LEVEL ${s.level}', style: KJ.t(20)),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: s.xp / need, color: KJ.gold, backgroundColor: KJ.maroon, minHeight: 10),
          Text('XP ${s.xp} / $need', style: KJ.t(12, color: KJ.lime)),
          const SizedBox(height: 10),
          Text('COMBAT SHEET', style: KJ.t(14, color: KJ.lime)),
          Text('Max HP ${p.maxHp.round()}\nDamage x${p.dmgMul.toStringAsFixed(2)}\nDamage reduction ${(p.armorRed * 100).round()}%\n'
              'Move speed ${p.speed.round()}\nCrit chance ${(p.crit * 100).toStringAsFixed(1)}%\nCooldowns x${p.cdMul.toStringAsFixed(2)}\n'
              'Detection range x${p.stealthMul.toStringAsFixed(2)}\nNoise x${p.noiseMul.toStringAsFixed(2)}\nAmmo capacity x${p.ammoMul.toStringAsFixed(2)}',
              style: KJ.t(12, w: FontWeight.w600, ls: 0.2)),
          const SizedBox(height: 8),
          Text('LOADOUT', style: KJ.t(14, color: KJ.lime)),
          Text('Ranged: ${p.wpn.name}\nMelee: ${p.melee.name}\nThrowable: ${p.thrown.name}\nGadget: ${p.gadget.name}\nAbility: ${p.ability.name}',
              style: KJ.t(11, w: FontWeight.w600, ls: 0.2)),
        ]),
      ),
    );
    return KScaffold(
      title: 'CHARACTER',
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        if (bc.maxWidth > 820) {
          return Padding(
            padding: const EdgeInsets.all(10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 5, child: stats),
              const SizedBox(width: 10),
              Expanded(flex: 4, child: sheet),
            ]),
          );
        }
        return SingleChildScrollView(padding: const EdgeInsets.all(10), child: Column(children: [sheet, const SizedBox(height: 10), stats]));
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
    c.save();
    c.translate(s.width / 2, s.height / 2);
    c.scale(3.2);
    paintRobot(c, RobotLook(KJ.mix(KJ.black, base[k], 0.55), base[(k + 1) % 3], KJ.lime, 0, 1, 26), 0, 0, -1.2, shadow: false);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) => old.camo != camo;
}
