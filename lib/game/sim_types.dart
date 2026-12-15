import 'dart:math' as math;
import 'dart:ui';
import '../core/save.dart';
import '../data/anims.dart';
import '../data/gear.dart';
import '../data/workshop.dart';

class GameConfig {
  int mode; // 0 campaign, 1 endless
  int mapIndex, stage, stageCount, diff, seed;
  bool coop;
  GameConfig({
    required this.mode,
    this.mapIndex = 0,
    this.stage = 1,
    this.stageCount = 20,
    this.diff = 1,
    this.seed = 1,
    this.coop = false,
  });

  Map<String, dynamic> toJson() => {
        'mode': mode, 'map': mapIndex, 'stage': stage, 'sc': stageCount,
        'diff': diff, 'seed': seed, 'coop': coop,
      };

  static GameConfig fromJson(Map m) => GameConfig(
        mode: m['mode'] as int, mapIndex: m['map'] as int, stage: m['stage'] as int,
        stageCount: m['sc'] as int, diff: m['diff'] as int, seed: m['seed'] as int,
        coop: m['coop'] as bool,
      );
}

class PInput {
  double mx = 0, my = 0, aim = 0;
  bool fire = false, crouch = false;
  bool melee = false, ability = false, gadget = false, throwIt = false, reload = false;

  void clearPulses() {
    melee = false;
    ability = false;
    gadget = false;
    throwIt = false;
    reload = false;
  }

  void mergePulses(PInput o) {
    melee = melee || o.melee;
    ability = ability || o.ability;
    gadget = gadget || o.gadget;
    throwIt = throwIt || o.throwIt;
    reload = reload || o.reload;
  }

  Map<String, dynamic> toJson() => {
        't': 'in',
        'mx': double.parse(mx.toStringAsFixed(2)),
        'my': double.parse(my.toStringAsFixed(2)),
        'a': double.parse(aim.toStringAsFixed(3)),
        'f': fire, 'c': crouch, 'm': melee, 'ab': ability, 'g': gadget, 'th': throwIt, 'r': reload,
      };

  void applyJson(Map m) {
    mx = (m['mx'] as num).toDouble();
    my = (m['my'] as num).toDouble();
    aim = (m['a'] as num).toDouble();
    fire = m['f'] as bool;
    crouch = m['c'] as bool;
    melee = melee || (m['m'] as bool);
    ability = ability || (m['ab'] as bool);
    gadget = gadget || (m['g'] as bool);
    throwIt = throwIt || (m['th'] as bool);
    reload = reload || (m['r'] as bool);
  }
}

class Loadout {
  String name;
  int level;
  List<int> stats;
  List<int> gear; // gadget, melee, ranged, throwable, ability
  List<int> eq; // workshop equipped index per tab (cosmetics)
  Map<String, double> bonus;
  Loadout(this.name, this.level, this.stats, this.gear, this.eq, this.bonus);

  static Loadout fromSave() => Loadout(Save.I.name, Save.I.level, List<int>.from(Save.I.stats),
      List<int>.from(Save.I.eqG), List<int>.from(Save.I.eq), Workshop.bonuses());

  Map<String, dynamic> toJson() => {'n': name, 'l': level, 's': stats, 'g': gear, 'e': eq, 'b': bonus};

  static Loadout fromJson(Map m) => Loadout(
        m['n'] as String, m['l'] as int, (m['s'] as List).cast<int>(), (m['g'] as List).cast<int>(),
        (m['e'] as List).cast<int>(),
        (m['b'] as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble())),
      );
}

class Mob {
  double x = 0, y = 0, ang = 0, hp = 1, maxHp = 1;
  double stun = 0, root = 0, slow = 1, px = 0, py = 0, burn = 0;
  double tx = 0, ty = 0; // network smoothing targets
  bool dead = false;
}

class PlayerE extends Mob {
  final int id;
  final String name;
  final Loadout lo;
  late Gear wpn, melee, thrown, gadget, ability;
  final PInput input = PInput();
  final PInput pending = PInput();

  bool down = false;
  double reviveProg = 0;
  double dmgMul = 1, armorRed = 0, speed = 190, spreadMul = 1, crit = 0.03, stealthMul = 1;
  double noiseMul = 1, cdMul = 1, ammoMul = 1, rofMul = 1, reloadMul = 1, regen = 0, viewMul = 1;
  double xpMul = 1, creditMul = 1, luck = 0;
  int mag = 0, reserve = 0, throwCount = 0, kills = 0;
  double fireT = 0, reloadT = 0, meleeT = 0, abilityCd = 0, gadgetCd = 0, throwT = 0, invuln = 0;
  double overclock = 0, barrier = 0, cloak = 0, berserk = 0, phase = 0, jam = 0, magnet = 0;
  double dashT = 0, dashX = 0, dashY = 0, flashT = 0, walk = 0, recoil = 0, meleeAnim = 0;
  int camo = 0, trail = 0, aura = 0;
  bool crouch = false;
  double lastShotAt = -10;

  PlayerE(this.id, this.name, this.lo) {
    wpn = GearDb.byId(lo.gear[2]);
    melee = GearDb.byId(lo.gear[1]);
    thrown = GearDb.byId(lo.gear[3]);
    gadget = GearDb.byId(lo.gear[0]);
    ability = GearDb.byId(lo.gear[4]);
    final List<int> s = lo.stats;
    final Map<String, double> b = lo.bonus;
    double bv(String k) => b[k] ?? 0;
    maxHp = (100 + s[0] * 8 + lo.level * 4) * (1 + bv('hp'));
    hp = maxHp;
    armorRed = math.min(0.7, s[1] * 0.012 + bv('armor'));
    dmgMul = 1 + s[2] * 0.04 + bv('dmg');
    speed = 190 * (1 + s[3] * 0.015 + bv('speed'));
    spreadMul = 1 / (1 + s[4] * 0.03 + bv('acc'));
    crit = 0.03 + s[4] * 0.005 + bv('crit');
    stealthMul = math.max(0.3, 1 - s[5] * 0.012 - bv('stealth'));
    noiseMul = math.max(0.3, 1 - s[5] * 0.008 - bv('quiet'));
    cdMul = math.max(0.4, 1 - s[6] * 0.015 - bv('cd'));
    ammoMul = 1 + s[7] * 0.03 + bv('ammo');
    rofMul = 1 + bv('rof');
    reloadMul = 1 / (1 + bv('reload'));
    regen = bv('regen') * 6;
    viewMul = 1 + bv('view');
    xpMul = 1 + bv('xp');
    creditMul = 1 + bv('credits');
    luck = bv('luck');
    camo = lo.eq[7];
    trail = lo.eq[9];
    aura = lo.eq[19];
    mag = wpn.p['mag']!.toInt();
    reserve = (mag * 5 * ammoMul).round();
    throwCount = thrown.p['count']!.toInt();
  }

  // helper to reset ammo etc. on spawn is done in constructor
}

class EnemyE extends Mob {
  final int id;
  final int type;
  int state = 0; // 0 patrol, 1 investigate, 2 alert
  double detect = 0, alertT = 0, fireT = 0, waitT = 0, invT = 0, stuckT = 0;
  double lastSeenX = 0, lastSeenY = 0, baseAng = 0, walk = 0;
  double ix = 0, iy = 0;
  List<Offset> patrol = [];
  int pi = 0, pdir = 1;
  bool seen = false, counted = false;
  double stuckX = 0, stuckY = 0;
  EnemyE(this.id, this.type);
}

class TrapE {
  final int def;
  final double x, y, ang, len;
  double timer = 0, disabled = 0, hitCd = 0, cd2 = 0, aim = 0;
  bool used = false;
  bool active = false;
  TrapE(this.def, this.x, this.y, this.ang, this.len);
}

class Bullet {
  double x, y, vx, vy, dmg, life, expl = 0;
  int owner; // >=0 player id, -1 enemy, -2 trap
  int pierce = 0, kind = 0; // 0 normal, 1 rocket, 2 rail, 3 flame, 4 trap
  bool crit = false;
  final Set<int> hit = {};
  int src = 0; // damage source type used for kills (0 bullet)
  Bullet(this.x, this.y, this.vx, this.vy, this.dmg, this.life, this.owner);
}

class Pickup {
  double x, y;
  int type;
  Pickup(this.x, this.y, this.type);
}

class Deployable {
  int kind; // 0 decoy,1 turret,2 mine,3 arcwire,4 smoke,5 fire,6 noise,7 sticky
  double x, y, r, life, t = 0, ang = 0, power = 1, fuse = 0;
  int owner;
  Deployable(this.kind, this.x, this.y, this.r, this.life, this.owner);
}

class Thrown {
  double sx, sy, tx, ty, t = 0, total;
  int type, owner;
  double dmg, radius, dur;
  Thrown(this.sx, this.sy, this.tx, this.ty, this.total, this.type, this.owner, this.dmg, this.radius, this.dur);
}

class Particle {
  double x, y, vx, vy, life, max, size;
  Color color;
  int type; // 0 spark, 1 smoke, 2 fire, 3 fuel, 4 ring
  Particle(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color, this.type) : max = life;
}

class Decal {
  final double x, y, r;
  final Color color;
  Decal(this.x, this.y, this.r, this.color);
}

class DeathAnimE {
  final double x, y, ang, kx, ky, seed;
  final KillAnim anim;
  final int etype, fluid;
  double t = 0;
  bool fxDone = false;
  DeathAnimE(this.x, this.y, this.ang, this.kx, this.ky, this.anim, this.etype, this.fluid, this.seed);
  // direction pointing away from the killer
  double get away => math.atan2(y - ky, x - kx);
}

class Corpse {
  final double x, y, ang, away, seed;
  final DeathStyle style;
  final int etype;
  Corpse(this.x, this.y, this.ang, this.away, this.style, this.etype, this.seed);
}

class CoreE {
  final double x, y;
  double hp = 300, maxHp = 300;
  bool get alive => hp > 0;
  CoreE(this.x, this.y);
}

class FloatMsg {
  String text;
  double life;
  Color color;
  FloatMsg(this.text, this.life, this.color);
}
