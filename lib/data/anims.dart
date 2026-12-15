import 'dart:math' as math;

/// How a robot comes apart / falls. 0-9 are plain, 10-19 are brutal (oil/fuel gore + fatality).
/// mask bits: head=1, torso=2, armL=4, armR=8, legL=16, legR=32
class DeathStyle {
  final double spin, slide, flat;
  final int mask, sparks, fuel;
  final bool explode;
  final double partSpeed;
  const DeathStyle(this.spin, this.slide, this.flat, this.mask, this.sparks, this.fuel,
      {this.explode = false, this.partSpeed = 1});
}

const List<DeathStyle> kStyles = [
  DeathStyle(0, 40, 0.30, 0, 6, 4), // 0 collapse back
  DeathStyle(1.5, 30, 0.20, 0, 8, 4), // 1 spin fall
  DeathStyle(0, 10, 0.35, 0, 4, 3), // 2 knees drop
  DeathStyle(0.3, 120, 0.25, 0, 10, 6), // 3 launched back
  DeathStyle(0.1, -25, 0.35, 0, 5, 3), // 4 crumple forward
  DeathStyle(0, 0, 0.30, 0, 34, 2), // 5 power down sparks
  DeathStyle(0, 20, 0.30, 1, 12, 6), // 6 head pop
  DeathStyle(0, 5, 0.25, 0, 6, 8), // 7 slump sit
  DeathStyle(2.5, 50, 0.30, 0, 10, 4), // 8 stagger twirl
  DeathStyle(0, 0, 0.40, 0, 8, 2), // 9 stiff fall
  DeathStyle(0, 30, 0.30, 1, 8, 34), // 10 decapitate
  DeathStyle(0, 20, 0.20, 48, 10, 40, partSpeed: 1.2), // 11 cut in half
  DeathStyle(0, 10, 0.30, 12, 8, 28), // 12 arm rip
  DeathStyle(0, 0, 0.0, 63, 40, 50, explode: true, partSpeed: 1.6), // 13 explode
  DeathStyle(0.2, 15, 0.30, 2, 20, 46), // 14 core rip
  DeathStyle(0, 0, 0.85, 0, 14, 38), // 15 crush flat
  DeathStyle(0.5, 0, 0.0, 63, 44, 22, explode: true, partSpeed: 2.0), // 16 shatter
  DeathStyle(0, 0, 0.30, 0, 10, 80), // 17 oil geyser
  DeathStyle(0, 60, 0.30, 9, 10, 32), // 18 impale
  DeathStyle(1.0, 0, 0.10, 63, 20, 46, partSpeed: 0.8), // 19 full dismantle
];

const List<String> _stealthNames = [
  'Silent Neck Snap', 'Core Pull', 'Shadow Slit', 'Cable Cut', 'Spine Lock',
  'Quiet Overload', 'Visor Smash', 'Back Plate Pry', 'Hush Choke', 'Needle Fuse',
];
const List<String> _stealthBrutal = [
  'Head Wrench Fatality', 'Torso Rip Fatality', 'Oil Fountain Fatality', 'Arm Extraction Fatality',
  'Core Crush Fatality', 'Visor Impale Fatality', 'Vertical Split Fatality', 'Spine Yank Fatality',
  'Reactor Burst Fatality', 'Total Teardown Fatality',
];
const List<String> _openNames = [
  'Point-Blank Pop', 'Spin Down', 'Knee Shot Drop', 'Launch Back', 'Slow Slump',
  'Overheat Pop', 'Ricochet Fall', 'Crumple Down', 'Cartwheel Fall', 'Static Shutdown',
];
const List<String> _openBrutal = [
  'Headshot Decapitation', 'Cut In Half', 'Limb Blast', 'Chain Explosion', 'Core Eruption',
  'Flatten Fatality', 'Shatter Burst', 'Oil Geyser', 'Impaled Fatality', 'Full Dismantle',
];

class KillAnim {
  final int id, cat, style, killerFx;
  final bool brutal;
  final String name;
  final double slow, dur, zoom;
  const KillAnim(this.id, this.cat, this.brutal, this.name, this.style, this.killerFx, this.slow, this.dur, this.zoom);
}

/// 40 unique kill animations:
/// category 0 = stealth (10 plain + 10 brutal), category 1 = open/detected (10 plain + 10 brutal)
class Anims {
  static final List<KillAnim> all = _build();

  static List<KillAnim> _build() {
    final List<KillAnim> l = [];
    const List<int> openOrder = [3, 6, 1, 9, 0, 2, 8, 4, 7, 5];
    const List<int> openBrutalOrder = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
    for (int i = 0; i < 10; i++) {
      l.add(KillAnim(l.length, 0, false, _stealthNames[i], i, i, 0.20 + (i % 5) * 0.03, 1.05 + (i % 4) * 0.1, 1.18 + (i % 3) * 0.06));
    }
    for (int i = 0; i < 10; i++) {
      l.add(KillAnim(l.length, 0, true, _stealthBrutal[i], 10 + i, 10 + i, 0.16 + (i % 5) * 0.02, 1.5 + (i % 3) * 0.1, 1.28 + (i % 3) * 0.06));
    }
    for (int i = 0; i < 10; i++) {
      l.add(KillAnim(l.length, 1, false, _openNames[i], openOrder[i], 20 + i, 0.26 + (i % 5) * 0.03, 0.85 + (i % 4) * 0.08, 1.12 + (i % 3) * 0.05));
    }
    for (int i = 0; i < 10; i++) {
      l.add(KillAnim(l.length, 1, true, _openBrutal[i], 10 + openBrutalOrder[(i + 3) % 10], 30 + i, 0.2 + (i % 5) * 0.02, 1.3 + (i % 3) * 0.1, 1.24 + (i % 3) * 0.06));
    }
    return l;
  }

  /// 50% chance to pull from the brutal set.
  static KillAnim pick(math.Random r, int cat) {
    final bool brutal = r.nextDouble() < 0.5;
    final int base = cat * 20 + (brutal ? 10 : 0);
    return all[base + r.nextInt(10)];
  }
}
