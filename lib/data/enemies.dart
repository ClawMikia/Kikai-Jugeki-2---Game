import 'dart:math' as math;

class EnemyDef {
  final int id, hat, pellets;
  final String name;
  final double hp, speed, vision, fov, dmg, rof, bspeed, spread, range, size;
  final bool boss;
  final int snd;
  const EnemyDef(this.id, this.name, this.hp, this.speed, this.vision, this.fov, this.dmg, this.rof,
      this.bspeed, this.spread, this.range, this.size, this.hat, this.snd,
      {this.pellets = 1, this.boss = false});
}

const List<EnemyDef> kEnemies = [
  EnemyDef(0, 'Gunin Rifle Bot', 60, 120, 380, 1.3, 9, 3.5, 650, 0.07, 420, 1.0, 0, 2),
  EnemyDef(1, 'Geondal SMG Bot', 45, 150, 320, 1.3, 6, 7, 620, 0.13, 330, 0.95, 1, 1),
  EnemyDef(2, 'Gyeongchal Pistol Bot', 55, 130, 400, 1.3, 11, 2.2, 700, 0.05, 400, 1.0, 2, 0),
  EnemyDef(3, 'Jeogyeok Sniper Bot', 40, 90, 620, 0.9, 38, 0.5, 1500, 0.01, 760, 1.0, 3, 4),
  EnemyDef(4, 'Jungmu Gatling Bot', 200, 80, 340, 1.4, 7, 9, 640, 0.12, 380, 1.25, 4, 5),
  EnemyDef(5, 'Jinap Shotgun Bot', 110, 110, 300, 1.4, 7, 1.1, 560, 0.25, 260, 1.1, 5, 3, pellets: 6),
  EnemyDef(6, 'Daejang Commander', 900, 110, 480, 1.6, 14, 6, 700, 0.06, 520, 1.5, 6, 2, boss: true),
  EnemyDef(7, 'Gwanggaeto Warlord Mech', 1500, 90, 520, 1.6, 12, 9, 680, 0.09, 560, 1.7, 4, 5, boss: true),
];

/// Spawn weights for enemy types 0..5 per map theme (0..5).
const List<List<double>> kThemeWeights = [
  [3, 1, 4, 2, 1, 1], // 0 city / police heavy
  [2, 4, 1, 1, 2, 2], // 1 gangster industrial
  [4, 1, 1, 3, 2, 1], // 2 military / sniper
  [2, 2, 2, 1, 3, 3], // 3 heavy / riot
  [3, 2, 2, 3, 1, 2], // 4 mixed
  [1, 2, 2, 2, 4, 3], // 5 fortress
];

int pickEnemyType(math.Random r, int theme, double prog) {
  final List<double> w = List<double>.from(kThemeWeights[theme % 6]);
  // later stages favor heavier units
  w[3] += prog * 2;
  w[4] += prog * 2;
  w[5] += prog;
  double total = 0;
  for (final double x in w) {
    total += x;
  }
  double roll = r.nextDouble() * total;
  for (int i = 0; i < w.length; i++) {
    roll -= w[i];
    if (roll <= 0) return i;
  }
  return 0;
}

class Diff {
  final String name;
  final double hp, dmg, vis, count, reward;
  const Diff(this.name, this.hp, this.dmg, this.vis, this.count, this.reward);
}

const List<Diff> kDiffs = [
  Diff('Rookie', 0.7, 0.7, 0.85, 0.8, 0.8),
  Diff('Veteran', 1.0, 1.0, 1.0, 1.0, 1.0),
  Diff('Elite', 1.4, 1.3, 1.15, 1.2, 1.5),
  Diff('Nightmare', 1.9, 1.7, 1.3, 1.4, 2.2),
];
