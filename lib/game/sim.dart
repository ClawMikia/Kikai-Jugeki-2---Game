import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import '../core/audio.dart';
import '../core/palette.dart';
import '../data/anims.dart';
import '../data/enemies.dart';
import '../data/gear.dart';
import '../data/quests.dart';
import '../data/traps_data.dart';
import 'level.dart';
import 'sim_types.dart';

double angDiff(double a, double b) {
  double d = a - b;
  while (d > math.pi) d -= 2 * math.pi;
  while (d < -math.pi) d += 2 * math.pi;
  return d;
}

double _r1(double v) => (v * 10).roundToDouble() / 10;

/// Current dynamic position of moving traps (saws).
Offset trapDynPos(TrapE t) {
  final TrapDef d = kTraps[t.def];
  if (d.arch != 6) return Offset(t.x, t.y);
  final double ph = t.timer * 2 * math.pi / d.period;
  if (d.id == 13) {
    return Offset(t.x + math.cos(ph) * 110, t.y + math.sin(ph) * 110);
  }
  return Offset(t.x + math.cos(t.ang) * math.sin(ph) * 150, t.y + math.sin(t.ang) * math.sin(ph) * 150);
}

class GameSim {
  final GameConfig cfg;
  final Level lv;
  final int role; // 0 single, 1 host, 2 client
  final int localId;
  final math.Random rng = math.Random();

  final List<PlayerE> players = [];
  final List<EnemyE> enemies = [];
  final List<Bullet> bullets = [];
  final List<Pickup> pickups = [];
  final List<Deployable> deploys = [];
  final List<Thrown> thrownList = [];
  final List<TrapE> traps = [];
  final List<CoreE> cores = [];
  final List<Particle> particles = [];
  final List<Decal> decals = [];
  final List<DeathAnimE> deaths = [];
  final List<Corpse> corpses = [];
  final List<FloatMsg> msgs = [];
  final List<List<dynamic>> events = [];

  int state = 0; // 0 running, 1 victory, 2 defeat
  double time = 0;
  int wave = 0, spawnLeft = 0, score = 0, alerts = 0, kills = 0, nextId = 1;
  double waveT = 4, spawnT = 0, tsc = 1.0;
  double timeScale = 1, slowT = 0, slowScale = 1, killZoom = 1, shake = 0, flashA = 0, radarT = 0;
  double exitPulse = 0;
  bool exitOpen = true;
  int enemiesAlive = 0;
  Int32List? flow;
  double flowT = 0;
  late Uint8List explored;
  final int exW, exH;
  double msgCooldown = 0;
  double lastAlertSfx = -5;
  late final Diff diff;
  int coresLeft = 0;
  int bossKills = 0;
  bool ghost = true;

  void Function(String kind, int n)? onStat;

  GameSim(this.cfg, this.lv, {this.role = 0, this.localId = 0})
      : exW = (lv.w / 4).ceil(),
        exH = (lv.h / 4).ceil() {
    diff = kDiffs[cfg.diff.clamp(0, 3)];
    explored = Uint8List(exW * exH);
    for (final TrapSpawn s in lv.traps) {
      traps.add(TrapE(s.def, s.x, s.y, s.ang, s.len));
    }
    for (final Offset c in lv.cores) {
      cores.add(CoreE(c.dx, c.dy));
    }
    coresLeft = cores.length;
    for (final PickupSpawn p in lv.pickups) {
      pickups.add(Pickup(p.x, p.y, p.type));
    }
    if (role != 2) {
      for (final EnemySpawn s in lv.enemies) {
        final EnemyE e = _makeEnemy(s.type, s.x, s.y, s.ang, s.patrol, 1.0);
        enemies.add(e);
      }
    }
    exitOpen = !(lv.objective == 1 || lv.objective == 2) || cfg.mode == 1;
    if (cfg.mode == 1) waveT = 4;
  }

  PlayerE addPlayer(int id, String name, Loadout lo) {
    final PlayerE p = PlayerE(id, name, lo);
    p.x = lv.spawn.dx + (id % 2) * 36;
    p.y = lv.spawn.dy + (id ~/ 2) * 36;
    p.tx = p.x;
    p.ty = p.y;
    players.add(p);
    return p;
  }

  PlayerE? get local {
    for (final PlayerE p in players) {
      if (p.id == localId) return p;
    }
    return players.isEmpty ? null : players.first;
  }

  PlayerE? playerById(int id) {
    for (final PlayerE p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  bool get isClient => role == 2;

  // ------------------------------------------------------------ helpers
  EnemyE _makeEnemy(int type, double x, double y, double ang, List<Offset> patrol, double hpMul) {
    final EnemyDef d = kEnemies[type];
    final EnemyE e = EnemyE(nextId++, type);
    e.x = x;
    e.y = y;
    e.tx = x;
    e.ty = y;
    e.ang = ang;
    e.baseAng = ang;
    e.maxHp = d.hp * diff.hp * hpMul;
    e.hp = e.maxHp;
    e.patrol = patrol;
    return e;
  }

  void emit(List<dynamic> ev) {
    if (role == 1) events.add(ev);
    handleEvent(ev);
  }

  void say(String s, [Color c = KJ.gold]) {
    msgs.add(FloatMsg(s, 3.0, c));
    if (msgs.length > 5) msgs.removeAt(0);
  }

  bool blocked(double x, double y, double r) =>
      lv.solidAt(x - r, y - r) || lv.solidAt(x + r, y - r) || lv.solidAt(x - r, y + r) || lv.solidAt(x + r, y + r);

  void moveMob(Mob m, double dx, double dy, double r) {
    final double dist = math.sqrt(dx * dx + dy * dy);
    final int n = math.max(1, (dist / 8).ceil());
    final double sx = dx / n, sy = dy / n;
    for (int i = 0; i < n; i++) {
      if (!blocked(m.x + sx, m.y, r)) m.x += sx;
      if (!blocked(m.x, m.y + sy, r)) m.y += sy;
    }
  }

  bool smokeAt(double x, double y) {
    for (final Deployable d in deploys) {
      if (d.kind == 4) {
        final double dx = x - d.x, dy = y - d.y;
        if (dx * dx + dy * dy < d.r * d.r) return true;
      }
    }
    return false;
  }

  bool sight(double x0, double y0, double x1, double y1) {
    if (!lv.los(x0, y0, x1, y1)) return false;
    for (final Deployable d in deploys) {
      if (d.kind != 4) continue;
      // coarse smoke block: segment passes through smoke circle
      final double dx = x1 - x0, dy = y1 - y0;
      final double l2 = dx * dx + dy * dy;
      if (l2 < 1) continue;
      double t = ((d.x - x0) * dx + (d.y - y0) * dy) / l2;
      t = t.clamp(0.0, 1.0);
      final double cx = x0 + dx * t - d.x, cy = y0 + dy * t - d.y;
      if (cx * cx + cy * cy < d.r * d.r * 0.7) return false;
    }
    return true;
  }

  // ------------------------------------------------------------ events (host + client)
  void handleEvent(List<dynamic> ev) {
    final String t = ev[0] as String;
    final PlayerE? lp = local;
    switch (t) {
      case 'k':
        {
          final int eid = ev[1] as int;
          final KillAnim a = Anims.all[ev[2] as int];
          final double x = (ev[3] as num).toDouble(), y = (ev[4] as num).toDouble();
          final double ang = (ev[5] as num).toDouble();
          final double kx = (ev[6] as num).toDouble(), ky = (ev[7] as num).toDouble();
          final int fluid = ev[8] as int;
          final int killer = ev[9] as int;
          final int src = ev[10] as int;
          final int etype = ev[11] as int;
          if (role == 2) enemies.removeWhere((EnemyE e) => e.id == eid);
          deaths.add(DeathAnimE(x, y, ang, kx, ky, a, etype, fluid, ((eid * 37) % 100) / 100.0));
          final double dl = lp == null ? 9999 : math.sqrt((lp.x - x) * (lp.x - x) + (lp.y - y) * (lp.y - y));
          if (dl < 650 || killer == localId) {
            slowT = a.dur;
            slowScale = a.slow;
            killZoom = a.zoom;
            Audio.I.sfx('slowmo', vol: 0.6);
          }
          Audio.I.sfx(a.cat == 0 ? 'stealth' : 'kill', vol: dl < 900 ? 1 : 0.4);
          if (a.brutal) Audio.I.sfx('brutal');
          shake = math.min(14, shake + (a.brutal ? 9 : 3));
          if (killer == localId || (src == 3 && dl < 1000)) {
            onStat?.call('kills', 1);
            if (a.cat == 0) onStat?.call('stealth', 1);
            if (a.brutal) onStat?.call('brutal', 1);
            if (src == 3) onStat?.call('trapkills', 1);
            if (src == 1 || src == 4) onStat?.call('melee', 1);
            if (src == 2 || src == 5) onStat?.call('explosive', 1);
            if (src == 5) onStat?.call('thrown', 1);
            if (kEnemies[etype].boss) onStat?.call('boss', 1);
          }
          if (a.brutal && (killer == localId)) say('FATALITY - ${a.name}', KJ.gold);
          break;
        }
      case 'b':
        {
          final double x = (ev[1] as num).toDouble(), y = (ev[2] as num).toDouble(), r = (ev[3] as num).toDouble();
          _explosionFx(x, y, r);
          if (lp != null) {
            final double dl = math.sqrt((lp.x - x) * (lp.x - x) + (lp.y - y) * (lp.y - y));
            Audio.I.sfx('explosion', vol: (1 - dl / 1200).clamp(0.15, 1.0));
            if (dl < 700) shake = math.min(16, shake + 8);
          }
          break;
        }
      case 's':
        {
          final String name = ev[1] as String;
          final double x = (ev[2] as num).toDouble(), y = (ev[3] as num).toDouble();
          if (lp == null) break;
          final double dl = math.sqrt((lp.x - x) * (lp.x - x) + (lp.y - y) * (lp.y - y));
          final double v = dl < 60 ? 1.0 : (1 - dl / 1100);
          if (v > 0.05) Audio.I.sfx(name, vol: v);
          break;
        }
      case 'h':
        _sparks((ev[1] as num).toDouble(), (ev[2] as num).toDouble(), 4, KJ.gold);
        break;
      case 'f':
        {
          final double x = (ev[1] as num).toDouble(), y = (ev[2] as num).toDouble(), a = (ev[3] as num).toDouble();
          for (int i = 0; i < 3; i++) {
            particles.add(Particle(x + math.cos(a) * 20, y + math.sin(a) * 20,
                math.cos(a) * 160 + (rng.nextDouble() - 0.5) * 80, math.sin(a) * 160 + (rng.nextDouble() - 0.5) * 80,
                0.12, 5, i == 0 ? KJ.gold : KJ.lime, 0));
          }
          break;
        }
      case 'm':
        say(ev[1] as String, ev.length > 2 ? KJ.lime : KJ.gold);
        break;
      case 'w':
        onStat?.call('waves', 1);
        say('WAVE ${ev[1]} CLEARED', KJ.lime);
        Audio.I.sfx('wave');
        break;
      case 'al':
        if (time - lastAlertSfx > 1.5) {
          lastAlertSfx = time;
          Audio.I.sfx('alert', vol: 0.8);
        }
        break;
    }
  }

  void _sparks(double x, double y, int n, Color c) {
    for (int i = 0; i < n; i++) {
      final double a = rng.nextDouble() * 6.283, s = 60 + rng.nextDouble() * 180;
      particles.add(Particle(x, y, math.cos(a) * s, math.sin(a) * s, 0.25 + rng.nextDouble() * 0.25, 2.5, c, 0));
    }
    if (particles.length > 900) particles.removeRange(0, 200);
  }

  void _explosionFx(double x, double y, double r) {
    particles.add(Particle(x, y, 0, 0, 0.45, r, KJ.gold, 4));
    for (int i = 0; i < 26; i++) {
      final double a = rng.nextDouble() * 6.283, s = 80 + rng.nextDouble() * r * 2;
      final bool fire = i % 3 != 0;
      particles.add(Particle(x, y, math.cos(a) * s, math.sin(a) * s, 0.4 + rng.nextDouble() * 0.5,
          fire ? 7 : 10, fire ? (i % 2 == 0 ? KJ.gold : KJ.maroon) : KJ.dark(KJ.maroon, 0.6), fire ? 2 : 1));
    }
    decals.add(Decal(x, y, r * 0.5, KJ.dark(KJ.maroon, 0.75)));
    if (decals.length > 700) decals.removeRange(0, 100);
    flashA = math.min(0.5, flashA + 0.15);
  }

  Color fluidColor(int f) {
    switch (f) {
      case 0:
        return KJ.mix(KJ.black, KJ.maroon, 0.45); // oil
      case 1:
        return KJ.mix(KJ.gold, KJ.black, 0.2); // gasoline
      default:
        return KJ.mix(KJ.lime, KJ.black, 0.1); // coolant
    }
  }

  // ------------------------------------------------------------ noise & alerts
  void makeNoise(double x, double y, double radius) {
    if (role == 2) return;
    for (final EnemyE e in enemies) {
      if (e.dead || e.state == 2) continue;
      final double dx = e.x - x, dy = e.y - y;
      double d = math.sqrt(dx * dx + dy * dy);
      if (!lv.los(x, y, e.x, e.y)) d *= 1.8;
      if (d < radius) {
        e.state = 1;
        e.ix = x;
        e.iy = y;
        e.invT = 7;
        e.detect = math.max(e.detect, 0.45);
        e.waitT = 0;
      }
    }
  }

  void alertEnemy(EnemyE e, double tx, double ty, {bool direct = true}) {
    if (e.state != 2) {
      if (direct && !e.counted) {
        e.counted = true;
        alerts++;
        ghost = false;
      }
      e.state = 2;
      emit(['al']);
    }
    e.alertT = 9;
    e.detect = 1;
    e.lastSeenX = tx;
    e.lastSeenY = ty;
    for (final EnemyE o in enemies) {
      if (o.dead || o.state == 2) continue;
      final double dx = o.x - e.x, dy = o.y - e.y;
      if (dx * dx + dy * dy < 420 * 420) {
        o.state = 2;
        o.alertT = 8;
        o.detect = 1;
        o.lastSeenX = tx;
        o.lastSeenY = ty;
      }
    }
  }

  // ------------------------------------------------------------ damage
  void hurtPlayer(PlayerE p, double dmg, {double fx = 0, double fy = 0}) {
    if (p.down || p.invuln > 0 || p.phase > 0 || dmg <= 0) return;
    double d = dmg * (1 - p.armorRed);
    if (p.barrier > 0) d *= 0.2;
    if (p.berserk > 0) d *= 1.25;
    p.hp -= d;
    p.flashT = 0.15;
    if (p.id == localId) {
      flashA = math.min(0.4, flashA + 0.08);
      Audio.I.sfx('hurt', vol: 0.5);
    }
    if (p.hp <= 0) {
      p.hp = 0;
      p.down = true;
      p.reviveProg = 0;
      if (p.id == localId) say('YOU ARE DOWN', KJ.maroon);
    }
  }

  void damageEnemy(EnemyE e, double dmg, int killer, int src, {double fx = 0, double fy = 0}) {
    if (e.dead || dmg <= 0) return;
    e.hp -= dmg;
    emit(['h', e.x, e.y]);
    final EnemyDef d = kEnemies[e.type];
    if (src != 3 || d.boss) {
      if (e.state != 2) alertEnemy(e, fx, fy, direct: src != 3);
    }
    if (e.hp <= 0) killEnemy(e, killer, src == 4 ? 0 : 1, src, fx, fy);
  }

  void killEnemy(EnemyE e, int killer, int cat, int src, double kx, double ky) {
    if (e.dead) return;
    e.dead = true;
    e.hp = 0;
    final KillAnim a = Anims.pick(rng, cat);
    final int fluid = rng.nextInt(3);
    emit(['k', e.id, a.id, _r1(e.x), _r1(e.y), _r1(e.ang), _r1(kx), _r1(ky), fluid, killer, src, e.type]);
    kills++;
    final PlayerE? kp = playerById(killer);
    if (kp != null) kp.kills++;
    score += kEnemies[e.type].boss ? 200 : 10;
    final EnemyDef d = kEnemies[e.type];
    if (d.boss) bossKills++;
    final double r = rng.nextDouble();
    if (r < 0.40 || d.boss) pickups.add(Pickup(e.x, e.y, 2));
    if (r > 0.88) pickups.add(Pickup(e.x + 8, e.y + 4, 0));
    if (r > 0.95) pickups.add(Pickup(e.x - 8, e.y, 1));
  }

  void explode(double x, double y, double radius, double dmg, int owner, {int src = 2, bool hurtPlayers = false}) {
    emit(['b', _r1(x), _r1(y), radius]);
    makeNoise(x, y, 900);
    for (final EnemyE e in List<EnemyE>.from(enemies)) {
      if (e.dead) continue;
      final double dx = e.x - x, dy = e.y - y;
      final double d = math.sqrt(dx * dx + dy * dy);
      if (d < radius + 12) {
        damageEnemy(e, dmg * (1 - 0.6 * d / (radius + 12)), owner, src, fx: x, fy: y);
      }
    }
    if (hurtPlayers) {
      for (final PlayerE p in players) {
        final double dx = p.x - x, dy = p.y - y;
        final double d = math.sqrt(dx * dx + dy * dy);
        if (d < radius) hurtPlayer(p, dmg * (1 - 0.6 * d / radius));
      }
    }
    for (final CoreE c in cores) {
      if (!c.alive) continue;
      final double dx = c.x - x, dy = c.y - y;
      if (dx * dx + dy * dy < (radius + 20) * (radius + 20) && owner >= 0) _damageCore(c, dmg, owner);
    }
  }

  void _damageCore(CoreE c, double dmg, int owner) {
    c.hp -= dmg;
    emit(['h', c.x, c.y]);
    if (c.hp <= 0) {
      c.hp = 0;
      coresLeft = cores.where((CoreE k) => k.alive).length;
      emit(['b', c.x, c.y, 140.0]);
      emit(['m', coresLeft == 0 ? 'ALL CORES DESTROYED - REACH THE EXIT' : 'CORE DESTROYED ($coresLeft left)']);
      if (owner == localId) onStat?.call('cores', 1);
      if (coresLeft == 0) exitOpen = true;
    }
  }

  // ------------------------------------------------------------ main update
  void update(double realDt) {
    if (realDt > 0.05) realDt = 0.05;
    if (slowT > 0) {
      slowT -= realDt;
    }
    final double target = slowT > 0 ? slowScale : 1.0;
    timeScale += (target - timeScale) * math.min(1.0, realDt * 12);
    final double zt = slowT > 0 ? killZoom : 1.0;
    killZoom = killZoom + (zt - killZoom) * math.min(1.0, realDt * 6);
    if (slowT <= 0 && (killZoom - 1).abs() < 0.01) killZoom = 1;
    final double dt = realDt * timeScale;
    _updateVisual(realDt, dt);
    exitPulse += realDt;
    for (final PlayerE p in players) {
      _updateExplored(p);
    }
    if (role == 2) {
      _smooth(realDt);
      return;
    }
    if (state != 0) return;
    time += dt;
    for (final PlayerE p in players) {
      _updatePlayer(p, dt);
    }
    if (flowT <= 0 && enemies.any((EnemyE e) => !e.dead && e.state == 2)) {
      flow = lv.flood(players.where((PlayerE p) => !p.down).map((PlayerE p) => Offset(p.x, p.y)).toList());
      flowT = 0.45;
    }
    flowT -= dt;
    for (final EnemyE e in enemies) {
      if (!e.dead) _updateEnemy(e, dt);
    }
    enemies.removeWhere((EnemyE e) => e.dead);
    _updateTraps(dt);
    _updateBullets(dt);
    _updateThrown(dt);
    _updateDeploys(dt);
    _updatePickups(dt);
    enemiesAlive = enemies.length;
    if (cfg.mode == 1) {
      _updateEndless(dt);
    } else {
      _updateCampaign();
    }
    if (players.isNotEmpty && players.every((PlayerE p) => p.down)) {
      state = 2;
      Audio.I.sfx('gameover');
    }
    if (radarT > 0) radarT -= dt;
  }

  void _updateExplored(PlayerE p) {
    final int cx = (p.x / Level.ts / 4).floor(), cy = (p.y / Level.ts / 4).floor();
    for (int dy = -2; dy <= 2; dy++) {
      for (int dx = -2; dx <= 2; dx++) {
        final int x = cx + dx, y = cy + dy;
        if (x < 0 || y < 0 || x >= exW || y >= exH) continue;
        explored[y * exW + x] = 1;
      }
    }
  }

  void _smooth(double dt) {
    final double k = math.min(1.0, dt * 16);
    for (final PlayerE p in players) {
      p.x += (p.tx - p.x) * k;
      p.y += (p.ty - p.y) * k;
      if (p.flashT > 0) p.flashT -= dt;
    }
    for (final EnemyE e in enemies) {
      e.x += (e.tx - e.x) * k;
      e.y += (e.ty - e.y) * k;
    }
    for (final Bullet b in bullets) {
      b.x += b.vx * dt;
      b.y += b.vy * dt;
    }
  }

  void _updateVisual(double realDt, double dt) {
    shake *= math.pow(0.02, realDt).toDouble();
    if (shake < 0.2) shake = 0;
    flashA = math.max(0, flashA - realDt * 1.2);
    for (final FloatMsg m in msgs) {
      m.life -= realDt;
    }
    msgs.removeWhere((FloatMsg m) => m.life <= 0);
    final double pdt = realDt * math.max(0.35, timeScale);
    for (final Particle p in particles) {
      p.life -= pdt;
      p.x += p.vx * pdt;
      p.y += p.vy * pdt;
      if (p.type == 3) {
        p.vx *= 0.94;
        p.vy *= 0.94;
      } else if (p.type == 1 || p.type == 2) {
        p.vx *= 0.96;
        p.vy *= 0.96;
      }
    }
    particles.removeWhere((Particle p) => p.life <= 0);
    for (final DeathAnimE d in deaths) {
      if (!d.fxDone) {
        d.fxDone = true;
        final DeathStyle s = kStyles[d.anim.style];
        final Color fc = fluidColor(d.fluid);
        _sparks(d.x, d.y, s.sparks, d.fluid == 2 ? KJ.lime : KJ.gold);
        final double away = d.away;
        for (int i = 0; i < s.fuel; i++) {
          final double a = away + (rng.nextDouble() - 0.5) * (d.anim.brutal ? 4.0 : 2.0);
          final double sp = 40 + rng.nextDouble() * (d.anim.brutal ? 260 : 140);
          particles.add(Particle(d.x, d.y, math.cos(a) * sp, math.sin(a) * sp, 0.5 + rng.nextDouble() * 0.6,
              2 + rng.nextDouble() * 3.5, fc, 3));
          if (rng.nextDouble() < 0.7) {
            final double dist = (sp * 0.5) * rng.nextDouble();
            decals.add(Decal(d.x + math.cos(a) * dist, d.y + math.sin(a) * dist, 3 + rng.nextDouble() * (d.anim.brutal ? 9 : 5), fc));
          }
        }
        if (decals.length > 700) decals.removeRange(0, 150);
      }
      d.t += realDt / d.anim.dur;
      final DeathStyle s = kStyles[d.anim.style];
      if (d.t < 0.6 && s.fuel >= 30 && rng.nextDouble() < 0.9) {
        final double a = rng.nextDouble() * 6.283;
        particles.add(Particle(d.x, d.y, math.cos(a) * 90, math.sin(a) * 90, 0.5, 3, fluidColor(d.fluid), 3));
      }
    }
    for (final DeathAnimE d in List<DeathAnimE>.from(deaths)) {
      if (d.t >= 1) {
        deaths.remove(d);
        corpses.add(Corpse(d.x, d.y, d.ang, d.away, kStyles[d.anim.style], d.etype, d.seed));
        if (corpses.length > 110) corpses.removeAt(0);
      }
    }
  }

  // ------------------------------------------------------------ players
  void _updatePlayer(PlayerE p, double dt) {
    final PInput inp = p.input;
    if (p.down) {
      // revive by teammate
      bool helping = false;
      for (final PlayerE o in players) {
        if (o.down || o == p) continue;
        final double dx = o.x - p.x, dy = o.y - p.y;
        if (dx * dx + dy * dy < 60 * 60) helping = true;
      }
      if (helping) {
        p.reviveProg += dt / 3.0;
        if (p.reviveProg >= 1) {
          p.down = false;
          p.hp = p.maxHp * 0.4;
          p.invuln = 2;
          emit(['m', '${p.name} REVIVED', 1]);
        }
      } else {
        p.reviveProg = math.max(0, p.reviveProg - dt * 0.3);
      }
      return;
    }
    // timers
    final bool wasReloading = p.reloadT > 0;
    p.fireT -= dt;
    p.reloadT -= dt;
    p.meleeT -= dt;
    p.abilityCd -= dt;
    p.gadgetCd -= dt;
    p.throwT -= dt;
    p.invuln -= dt;
    p.overclock -= dt;
    p.barrier -= dt;
    p.cloak -= dt;
    p.berserk -= dt;
    p.phase -= dt;
    p.jam -= dt;
    p.magnet -= dt;
    p.flashT -= dt;
    p.recoil -= dt * 6;
    p.meleeAnim -= dt;
    if (wasReloading && p.reloadT <= 0) {
      p.reloadT = 0;
      final int need = p.wpn.p['mag']!.toInt() - p.mag;
      final int take = math.min(need, p.reserve);
      p.mag += take;
      p.reserve -= take;
    }
    if (p.regen > 0 && p.hp < p.maxHp) p.hp = math.min(p.maxHp, p.hp + p.regen * dt);
    if (p.burn > 0) {
      p.burn -= dt;
      hurtPlayer(p, 8 * dt);
    }
    if (p.stun > 0) {
      p.stun -= dt;
    }
    if (p.root > 0) p.root -= dt;

    p.ang = inp.aim;
    p.crouch = inp.crouch;
    // movement
    double mx = inp.mx, my = inp.my;
    final double ml = math.sqrt(mx * mx + my * my);
    if (ml > 1) {
      mx /= ml;
      my /= ml;
    }
    double spd = p.speed * (p.crouch ? 0.55 : 1.0) * (p.overclock > 0 ? 1.25 : 1.0) * p.slow;
    if (p.stun > 0 || p.root > 0) spd = 0;
    if (p.dashT > 0) {
      p.dashT -= dt;
      moveMob(p, p.dashX * 760 * dt, p.dashY * 760 * dt, 12);
    } else {
      moveMob(p, mx * spd * dt + p.px * dt, my * spd * dt + p.py * dt, 12);
    }
    p.px = 0;
    p.py = 0;
    p.slow = 1;
    if (ml > 0.1 && spd > 0) p.walk += dt * 9;
    if (ml > 0.1 && !p.crouch && (time * 3).floor() != ((time - dt) * 3).floor()) {
      makeNoise(p.x, p.y, 150 * p.noiseMul);
    }
    // weapons
    final Map<String, double> w = p.wpn.p;
    if (inp.reload && p.reloadT <= 0 && p.mag < w['mag']!.toInt() && p.reserve > 0) {
      _startReload(p);
    }
    if (inp.fire && p.stun <= 0 && p.fireT <= 0 && p.reloadT <= 0 && p.dashT <= 0) {
      if (p.mag > 0) {
        _fire(p);
      } else if (p.reserve > 0) {
        _startReload(p);
      } else {
        p.fireT = 0.3;
        if (p.id == localId) Audio.I.sfx('empty');
      }
    }
    if (inp.melee && p.stun <= 0) _meleeAttack(p);
    if (inp.ability && p.abilityCd <= 0 && p.stun <= 0) _useAbility(p);
    if (inp.gadget && p.gadgetCd <= 0 && p.stun <= 0) _useGadget(p);
    if (inp.throwIt && p.throwT <= 0 && p.throwCount > 0 && p.stun <= 0) _throw(p);
    inp.clearPulses();
    // objects: cores via bullets handled in bullet update
  }

  void _startReload(PlayerE p) {
    p.reloadT = p.wpn.p['reload']! * p.reloadMul;
    if (p.reloadT <= 0) p.reloadT = 0.1;
    emit(['s', 'reload', p.x, p.y]);
    if (p.id == localId) onStat?.call('reload', 1);
  }

  void _fire(PlayerE p) {
    final Map<String, double> w = p.wpn.p;
    final int pellets = w['pellets']!.toInt();
    final double rof = w['rof']! * p.rofMul * (p.overclock > 0 ? 1.6 : 1.0);
    p.fireT = 1 / rof;
    p.mag--;
    p.recoil = 1;
    p.lastShotAt = time;
    final double moving = (p.input.mx.abs() + p.input.my.abs()) > 0.1 ? 1.25 : 1.0;
    final double spreadBase = w['spread']! * p.spreadMul * (p.crouch ? 0.6 : 1.0) * moving;
    final double dmgBase = w['dmg']! * p.dmgMul * (p.berserk > 0 ? 1.8 : 1.0);
    final bool crit = rng.nextDouble() < p.crit;
    final int arch = p.wpn.arch;
    for (int i = 0; i < pellets; i++) {
      final double a = p.ang + (rng.nextDouble() - 0.5) * 2 * spreadBase;
      final double sp = w['speed']! * (arch == 9 ? (0.6 + rng.nextDouble() * 0.4) : 1.0);
      final Bullet b = Bullet(p.x + math.cos(a) * 18, p.y + math.sin(a) * 18, math.cos(a) * sp, math.sin(a) * sp,
          dmgBase * (crit ? 2.0 : 1.0), w['life']!, p.id);
      b.pierce = w['pierce']!.toInt();
      b.expl = w['expl']!;
      b.crit = crit;
      b.kind = arch == 7 ? 1 : (arch == 8 ? 2 : (arch == 9 ? 3 : 0));
      bullets.add(b);
    }
    emit(['f', _r1(p.x), _r1(p.y), _r1(p.ang)]);
    emit(['s', 'shot${w['snd']!.toInt()}', _r1(p.x), _r1(p.y)]);
    makeNoise(p.x, p.y, w['noise']! * p.noiseMul);
    if (p.id == localId) onStat?.call('shots', 1);
  }

  void _meleeAttack(PlayerE p) {
    if (p.meleeT > 0) return;
    final Map<String, double> w = p.melee.p;
    p.meleeT = w['cd']!;
    p.meleeAnim = 0.22;
    emit(['s', 'melee', p.x, p.y]);
    final double range = w['range']!;
    final double dmg = w['dmg']! * p.dmgMul * (p.berserk > 0 ? 1.8 : 1.0);
    // look for nearest valid target in a forward arc
    EnemyE? best;
    double bd = 1e9;
    for (final EnemyE e in enemies) {
      if (e.dead) continue;
      final double dx = e.x - p.x, dy = e.y - p.y;
      final double d = math.sqrt(dx * dx + dy * dy);
      final bool unaware = e.state != 2 && e.detect < 0.8;
      final double reach = (unaware ? range * 1.35 : range) + 14;
      if (d > reach) continue;
      if (d > 20 && angDiff(math.atan2(dy, dx), p.ang).abs() > 1.25) continue;
      if (d < bd) {
        bd = d;
        best = e;
      }
    }
    if (best != null) {
      final EnemyDef def = kEnemies[best.type];
      final bool unaware = best.state != 2 && best.detect < 0.8;
      if (unaware && !def.boss) {
        // lunge behind them for a cinematic takedown
        killEnemy(best, p.id, 0, 4, p.x, p.y);
      } else {
        final double stun = w['stun']!;
        for (final EnemyE e in List<EnemyE>.from(enemies)) {
          if (e.dead) continue;
          final double dx = e.x - p.x, dy = e.y - p.y;
          final double d = math.sqrt(dx * dx + dy * dy);
          if (d > range + 14) continue;
          if (d > 20 && angDiff(math.atan2(dy, dx), p.ang).abs() > 1.25) continue;
          final bool crit = rng.nextDouble() < p.crit;
          damageEnemy(e, dmg * (crit ? 2 : 1) * (unaware && def.boss ? 2.5 : 1), p.id, 1, fx: p.x, fy: p.y);
          if (!e.dead) {
            if (stun > 0) e.stun = math.max(e.stun, stun);
            final double kn = w['knock']!;
            if (kn > 0 && d > 0.1) moveMob(e, dx / d * kn, dy / d * kn, 13);
          }
        }
      }
    }
    for (final CoreE c in cores) {
      if (!c.alive) continue;
      final double dx = c.x - p.x, dy = c.y - p.y;
      if (dx * dx + dy * dy < (range + 30) * (range + 30)) _damageCore(c, dmg, p.id);
    }
    makeNoise(p.x, p.y, 140 * p.noiseMul);
    moveMob(p, math.cos(p.ang) * 10, math.sin(p.ang) * 10, 12);
  }

  void _useAbility(PlayerE p) {
    final double pw = p.ability.p['power']!;
    p.abilityCd = p.ability.p['cd']! * p.cdMul;
    emit(['s', 'ability', p.x, p.y]);
    if (p.id == localId) onStat?.call('ability', 1);
    switch (p.ability.arch) {
      case 0:
        p.dashT = 0.22 + pw * 0.03;
        p.dashX = math.cos(p.input.mx.abs() + p.input.my.abs() > 0.1 ? math.atan2(p.input.my, p.input.mx) : p.ang);
        p.dashY = math.sin(p.input.mx.abs() + p.input.my.abs() > 0.1 ? math.atan2(p.input.my, p.input.mx) : p.ang);
        p.invuln = p.dashT + 0.1;
        emit(['s', 'dash', p.x, p.y]);
        if (p.id == localId) onStat?.call('dash', 1);
        break;
      case 1:
        p.overclock = 4 + pw * 2;
        break;
      case 2:
        p.barrier = 3 + pw * 1.5;
        break;
      case 3:
        p.cloak = 4 + pw * 2;
        break;
      case 4:
        for (final EnemyE e in enemies) {
          if (e.dead) continue;
          final double dx = e.x - p.x, dy = e.y - p.y;
          final double d = math.sqrt(dx * dx + dy * dy);
          if (d < 230 + pw * 30) {
            e.stun = 2 + pw;
            if (d > 1) moveMob(e, dx / d * 70, dy / d * 70, 13);
            damageEnemy(e, 15 * pw * p.dmgMul, p.id, 2, fx: p.x, fy: p.y);
          }
        }
        particles.add(Particle(p.x, p.y, 0, 0, 0.5, 230, KJ.lime, 4));
        makeNoise(p.x, p.y, 500);
        break;
      case 5:
        p.hp = math.min(p.maxHp, p.hp + p.maxHp * (0.35 + pw * 0.1));
        break;
      case 6:
        p.berserk = 5 + pw * 1.5;
        break;
      case 7:
        p.magnet = 1;
        for (final Pickup k in pickups) {
          final double dx = k.x - p.x, dy = k.y - p.y;
          if (dx * dx + dy * dy < 650 * 650) {
            k.x = p.x;
            k.y = p.y;
          }
        }
        break;
      case 8:
        makeNoise(p.x + math.cos(p.ang) * 320, p.y + math.sin(p.ang) * 320, 600);
        deploys.add(Deployable(6, p.x + math.cos(p.ang) * 320, p.y + math.sin(p.ang) * 320, 30, 4, p.id));
        break;
      case 9:
        p.phase = 1.8 + pw * 0.7;
        break;
    }
  }

  void _useGadget(PlayerE p) {
    final double pw = p.gadget.p['power']!;
    p.gadgetCd = p.gadget.p['cd']! * p.cdMul;
    emit(['s', 'gadget', p.x, p.y]);
    if (p.id == localId) onStat?.call('gadget', 1);
    switch (p.gadget.arch) {
      case 0:
        deploys.add(Deployable(0, p.x, p.y, 20, 10 + pw * 3, p.id));
        break;
      case 1:
        radarT = 6 + pw * 2;
        break;
      case 2:
        final Deployable m = Deployable(2, p.x, p.y, 20, 90, p.id);
        m.power = pw;
        deploys.add(m);
        break;
      case 3:
        final Deployable t = Deployable(1, p.x + math.cos(p.ang) * 28, p.y + math.sin(p.ang) * 28, 20, 16 + pw * 4, p.id);
        t.power = pw;
        deploys.add(t);
        break;
      case 4:
        for (final TrapE t in traps) {
          final double dx = t.x - p.x, dy = t.y - p.y;
          if (dx * dx + dy * dy < 450 * 450) t.disabled = 10 + pw * 3;
        }
        particles.add(Particle(p.x, p.y, 0, 0, 0.5, 450, KJ.lime, 4));
        break;
      case 5:
        p.dashT = 0.16;
        p.dashX = math.cos(p.ang);
        p.dashY = math.sin(p.ang);
        break;
      case 6:
        p.jam = 8 + pw * 2;
        break;
      case 7:
        p.hp = math.min(p.maxHp, p.hp + 30 + pw * 15);
        break;
      case 8:
        final Deployable a = Deployable(3, p.x, p.y, 18, 40, p.id);
        a.ang = p.ang + math.pi / 2;
        a.power = pw;
        deploys.add(a);
        break;
      case 9:
        p.reserve += (p.wpn.p['mag']! * 3 * p.ammoMul).round();
        break;
    }
  }

  void _throw(PlayerE p) {
    p.throwT = 0.5;
    p.throwCount--;
    final Map<String, double> w = p.thrown.p;
    final double dist = 380;
    double tx = p.x + math.cos(p.ang) * dist, ty = p.y + math.sin(p.ang) * dist;
    // stop at walls
    for (double d = 30; d <= dist; d += 20) {
      if (lv.solidAt(p.x + math.cos(p.ang) * d, p.y + math.sin(p.ang) * d)) {
        tx = p.x + math.cos(p.ang) * (d - 24);
        ty = p.y + math.sin(p.ang) * (d - 24);
        break;
      }
    }
    thrownList.add(Thrown(p.x, p.y, tx, ty, 0.55, p.thrown.arch, p.id,
        w['dmg']! * p.dmgMul, w['radius']!, w['dur']!));
    emit(['s', 'throw', p.x, p.y]);
    if (p.id == localId) onStat?.call('throw', 1);
  }

  void _land(Thrown t) {
    switch (t.type) {
      case 0:
        explode(t.tx, t.ty, t.radius, t.dmg, t.owner, src: 5);
        break;
      case 1:
        deploys.add(Deployable(4, t.tx, t.ty, t.radius, t.dur, t.owner));
        emit(['s', 'throw', t.tx, t.ty]);
        break;
      case 2:
        for (final EnemyE e in enemies) {
          if (e.dead) continue;
          final double dx = e.x - t.tx, dy = e.y - t.ty;
          if (dx * dx + dy * dy < t.radius * t.radius && lv.los(t.tx, t.ty, e.x, e.y)) e.stun = t.dur;
        }
        particles.add(Particle(t.tx, t.ty, 0, 0, 0.35, t.radius, KJ.gold, 4));
        emit(['s', 'zap', t.tx, t.ty]);
        flashA = 0.4;
        makeNoise(t.tx, t.ty, 500);
        break;
      case 3:
        for (final EnemyE e in List<EnemyE>.from(enemies)) {
          if (e.dead) continue;
          final double dx = e.x - t.tx, dy = e.y - t.ty;
          if (dx * dx + dy * dy < t.radius * t.radius) {
            e.stun = t.dur;
            damageEnemy(e, t.dmg, t.owner, 5, fx: t.tx, fy: t.ty);
          }
        }
        for (final TrapE tr in traps) {
          final double dx = tr.x - t.tx, dy = tr.y - t.ty;
          if (dx * dx + dy * dy < t.radius * t.radius) tr.disabled = t.dur + 6;
        }
        particles.add(Particle(t.tx, t.ty, 0, 0, 0.5, t.radius, KJ.lime, 4));
        emit(['s', 'zap', t.tx, t.ty]);
        break;
      case 4:
        deploys.add(Deployable(5, t.tx, t.ty, t.radius, t.dur, t.owner)..power = t.dmg);
        emit(['s', 'flame', t.tx, t.ty]);
        break;
      case 5:
        final Deployable d = Deployable(7, t.tx, t.ty, t.radius, 5, t.owner);
        d.fuse = t.dur;
        d.power = t.dmg;
        deploys.add(d);
        break;
      case 6:
        deploys.add(Deployable(6, t.tx, t.ty, 24, t.dur, t.owner));
        break;
      case 7:
        for (int i = 0; i < 5; i++) {
          final double a = rng.nextDouble() * 6.283, d = 40 + rng.nextDouble() * 110;
          thrownList.add(Thrown(t.tx, t.ty, t.tx + math.cos(a) * d, t.ty + math.sin(a) * d,
              0.2 + rng.nextDouble() * 0.5, 0, t.owner, t.dmg, t.radius, 0));
        }
        break;
    }
  }

  void _updateThrown(double dt) {
    for (final Thrown t in List<Thrown>.from(thrownList)) {
      t.t += dt;
      if (t.t >= t.total) {
        thrownList.remove(t);
        // land on a floor tile
        if (lv.solidAt(t.tx, t.ty)) {
          // pull back toward start
          final double dx = t.sx - t.tx, dy = t.sy - t.ty;
          t.tx += dx * 0.2;
          t.ty += dy * 0.2;
        }
        _land(t);
      }
    }
  }

  void _updateDeploys(double dt) {
    for (final Deployable d in List<Deployable>.from(deploys)) {
      d.life -= dt;
      d.t += dt;
      switch (d.kind) {
        case 0:
        case 6:
          if ((d.t * 1.0).floor() != ((d.t - dt) * 1.0).floor()) makeNoise(d.x, d.y, d.kind == 6 ? 520 : 400);
          break;
        case 1:
          {
            EnemyE? tgt;
            double bd = 450 * 450;
            for (final EnemyE e in enemies) {
              if (e.dead) continue;
              final double dx = e.x - d.x, dy = e.y - d.y;
              final double dd = dx * dx + dy * dy;
              if (dd < bd && lv.los(d.x, d.y, e.x, e.y)) {
                bd = dd;
                tgt = e;
              }
            }
            if (tgt != null) {
              d.ang = math.atan2(tgt.y - d.y, tgt.x - d.x);
              d.fuse -= dt;
              if (d.fuse <= 0) {
                d.fuse = 0.16;
                final double a = d.ang + (rng.nextDouble() - 0.5) * 0.08;
                final Bullet b = Bullet(d.x + math.cos(a) * 16, d.y + math.sin(a) * 16, math.cos(a) * 950, math.sin(a) * 950,
                    9 * d.power, 0.8, d.owner);
                bullets.add(b);
                emit(['s', 'shot1', d.x, d.y]);
                makeNoise(d.x, d.y, 450);
              }
            }
            break;
          }
        case 2:
          for (final EnemyE e in enemies) {
            if (e.dead) continue;
            final double dx = e.x - d.x, dy = e.y - d.y;
            if (dx * dx + dy * dy < 38 * 38) {
              deploys.remove(d);
              explode(d.x, d.y, 115, 90 * d.power, d.owner, src: 2);
              break;
            }
          }
          break;
        case 3:
          {
            final double hx = math.cos(d.ang) * 70, hy = math.sin(d.ang) * 70;
            for (final EnemyE e in List<EnemyE>.from(enemies)) {
              if (e.dead) continue;
              final double dx = e.x - d.x, dy = e.y - d.y;
              final double l2 = hx * hx * 4 + hy * hy * 4;
              double u = ((dx + hx) * hx * 2 + (dy + hy) * hy * 2) / l2;
              u = u.clamp(0.0, 1.0);
              final double cx = d.x - hx + hx * 2 * u - e.x, cy = d.y - hy + hy * 2 * u - e.y;
              if (cx * cx + cy * cy < 16 * 16 && e.stun <= 0) {
                e.stun = 2.5 + d.power * 0.5;
                damageEnemy(e, 12 * d.power, d.owner, 3, fx: d.x, fy: d.y);
                emit(['s', 'zap', d.x, d.y]);
              }
            }
            break;
          }
        case 5:
          for (final EnemyE e in List<EnemyE>.from(enemies)) {
            if (e.dead) continue;
            final double dx = e.x - d.x, dy = e.y - d.y;
            if (dx * dx + dy * dy < d.r * d.r) {
              damageEnemy(e, d.power * 0.9 * dt, d.owner, 5, fx: d.x, fy: d.y);
              e.burn = 1.5;
            }
          }
          if (rng.nextDouble() < 0.6) {
            final double a = rng.nextDouble() * 6.283, rr = rng.nextDouble() * d.r;
            particles.add(Particle(d.x + math.cos(a) * rr, d.y + math.sin(a) * rr, 0, -30, 0.5, 6, rng.nextBool() ? KJ.gold : KJ.maroon, 2));
          }
          break;
        case 7:
          d.fuse -= dt;
          if (d.fuse <= 0) {
            deploys.remove(d);
            explode(d.x, d.y, d.r, d.power, d.owner, src: 5);
            continue;
          }
          break;
      }
      if (d.life <= 0) deploys.remove(d);
    }
  }

  void _updatePickups(double dt) {
    for (final Pickup k in List<Pickup>.from(pickups)) {
      for (final PlayerE p in players) {
        if (p.down) continue;
        final double dx = k.x - p.x, dy = k.y - p.y;
        final double rr = 26 + (p.magnet > 0 ? 80 : 0);
        if (dx * dx + dy * dy < rr * rr) {
          bool take = true;
          switch (k.type) {
            case 0:
              p.reserve += (p.wpn.p['mag']! * 1.5 * p.ammoMul).round();
              break;
            case 1:
              if (p.hp >= p.maxHp) {
                take = false;
              } else {
                p.hp = math.min(p.maxHp, p.hp + p.maxHp * 0.3);
                if (p.id == localId) onStat?.call('heal', 1);
              }
              break;
            case 2:
              if (p.id == localId) {
                _pendingCredits += (25 * p.creditMul * (1 + p.luck)).round();
              }
              break;
            case 3:
              p.throwCount += 1;
              break;
            case 4:
              if (p.id == localId) _pendingXp += 30;
              break;
          }
          if (take) {
            pickups.remove(k);
            if (p.id == localId) Audio.I.sfx('pickup', vol: 0.7);
            break;
          }
        }
      }
    }
  }

  int _pendingCredits = 0, _pendingXp = 0;
  int get pendingCredits => _pendingCredits;
  int get pendingXp => _pendingXp;

  // ------------------------------------------------------------ bullets
  void _updateBullets(double dt) {
    for (final Bullet b in List<Bullet>.from(bullets)) {
      final double dist = math.sqrt(b.vx * b.vx + b.vy * b.vy) * dt;
      final int steps = math.max(1, (dist / 14).ceil());
      final double sx = b.vx * dt / steps, sy = b.vy * dt / steps;
      b.life -= dt;
      bool dead = b.life <= 0;
      for (int s = 0; s < steps && !dead; s++) {
        b.x += sx;
        b.y += sy;
        if (lv.solidAt(b.x, b.y)) {
          if (b.expl > 0) explode(b.x - sx, b.y - sy, b.expl, b.dmg, b.owner, src: 2, hurtPlayers: false);
          _sparks(b.x - sx, b.y - sy, 3, KJ.gold);
          dead = true;
          break;
        }
        if (b.owner >= 0) {
          for (final EnemyE e in List<EnemyE>.from(enemies)) {
            if (e.dead || b.hit.contains(e.id)) continue;
            final double dx = e.x - b.x, dy = e.y - b.y;
            final double rr = 14 * kEnemies[e.type].size;
            if (dx * dx + dy * dy < rr * rr) {
              b.hit.add(e.id);
              if (b.expl > 0) {
                explode(b.x, b.y, b.expl, b.dmg, b.owner, src: 2);
                dead = true;
                break;
              }
              damageEnemy(e, b.dmg, b.owner, 0, fx: b.x - sx * 6, fy: b.y - sy * 6);
              if (b.kind == 3) e.burn = 2;
              if (b.pierce <= 0) {
                dead = true;
                break;
              }
              b.pierce--;
            }
          }
          if (!dead) {
            for (final CoreE c in cores) {
              if (!c.alive) continue;
              final double dx = c.x - b.x, dy = c.y - b.y;
              if (dx * dx + dy * dy < 28 * 28) {
                _damageCore(c, b.dmg, b.owner);
                dead = true;
                break;
              }
            }
          }
        } else {
          for (final PlayerE p in players) {
            if (p.down) continue;
            final double dx = p.x - b.x, dy = p.y - b.y;
            if (dx * dx + dy * dy < 14 * 14) {
              if (p.phase > 0) continue;
              if (b.expl > 0) {
                explode(b.x, b.y, b.expl, b.dmg, b.owner, hurtPlayers: true);
              } else {
                hurtPlayer(p, b.dmg, fx: b.x, fy: b.y);
                emit(['h', p.x, p.y]);
              }
              dead = true;
              break;
            }
          }
        }
      }
      if (dead) bullets.remove(b);
    }
  }

  // ------------------------------------------------------------ enemies
  void _enemyShoot(EnemyE e, EnemyDef d, double tx, double ty) {
    e.fireT = 1 / d.rof;
    final double base = math.atan2(ty - e.y, tx - e.x);
    for (int i = 0; i < d.pellets; i++) {
      final double a = base + (rng.nextDouble() - 0.5) * 2 * d.spread;
      final Bullet b = Bullet(e.x + math.cos(a) * 20, e.y + math.sin(a) * 20, math.cos(a) * d.bspeed,
          math.sin(a) * d.bspeed, d.dmg * diff.dmg, d.range / d.bspeed + 0.3, -1);
      bullets.add(b);
    }
    emit(['f', _r1(e.x), _r1(e.y), _r1(base)]);
    emit(['s', 'shot${d.snd}', _r1(e.x), _r1(e.y)]);
  }

  Offset? _flowStep(double x, double y) {
    final Int32List? f = flow;
    if (f == null) return null;
    const double ts = Level.ts;
    final int tx = (x / ts).floor(), ty = (y / ts).floor();
    if (tx < 0 || ty < 0 || tx >= lv.w || ty >= lv.h) return null;
    int best = f[ty * lv.w + tx];
    if (best < 0) return null;
    int bx = tx, by = ty;
    for (int dy = -1; dy <= 1; dy++) {
      for (int dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final int nx = tx + dx, ny = ty + dy;
        if (lv.isSolidT(nx, ny)) continue;
        if (dx != 0 && dy != 0 && (lv.isSolidT(tx + dx, ty) || lv.isSolidT(tx, ty + dy))) continue;
        final int d = f[ny * lv.w + nx];
        if (d >= 0 && d < best) {
          best = d;
          bx = nx;
          by = ny;
        }
      }
    }
    if (bx == tx && by == ty) return null;
    return Offset(bx * ts + ts / 2, by * ts + ts / 2);
  }

  void _steer(EnemyE e, double gx, double gy, double speed, double dt) {
    final double dx = gx - e.x, dy = gy - e.y;
    final double d = math.sqrt(dx * dx + dy * dy);
    if (d < 2) return;
    moveMob(e, dx / d * speed * dt, dy / d * speed * dt, 13 * kEnemies[e.type].size);
  }

  void _updateEnemy(EnemyE e, double dt) {
    final EnemyDef d = kEnemies[e.type];
    if (e.stun > 0) {
      e.stun -= dt;
      e.slow = 1;
      return;
    }
    if (e.burn > 0) {
      e.burn -= dt;
      damageEnemy(e, 10 * dt, -3, 3);
      if (e.dead) return;
    }
    e.fireT -= dt;
    final double slow = e.slow;
    e.slow = 1;
    if (e.root > 0) {
      e.root -= dt;
    }
    final double mobSpeed = d.speed * slow * (e.root > 0 ? 0 : 1);

    // perception
    PlayerE? tgt;
    double td = 1e9;
    bool canSee = false;
    bool anyView = false;
    for (final PlayerE p in players) {
      if (p.down) continue;
      final double dx = p.x - e.x, dy = p.y - e.y;
      final double dist = math.sqrt(dx * dx + dy * dy);
      if (dist < 620 && sight(e.x, e.y, p.x, p.y)) anyView = true;
      double vis = d.vision * diff.vis * p.stealthMul * (p.crouch ? 0.65 : 1.0);
      if (p.cloak > 0) vis *= 0.12;
      if (smokeAt(p.x, p.y)) vis *= 0.1;
      if (p.jam > 0) vis *= 0.7;
      if (dist < vis) {
        final double diffA = angDiff(math.atan2(dy, dx), e.ang).abs();
        final bool inCone = e.state == 2 || diffA < d.fov / 2 || dist < 55;
        if (inCone && sight(e.x, e.y, p.x, p.y)) {
          if (dist < td) {
            td = dist;
            tgt = p;
            canSee = true;
          }
        }
      }
    }
    e.seen = anyView || radarT > 0;

    if (canSee && tgt != null) {
      final double vis = d.vision * diff.vis * tgt.stealthMul * (tgt.crouch ? 0.65 : 1.0);
      final double rate = ((1 - td / math.max(vis, 1)) * 2.4 + 0.5) * (e.state == 1 ? 1.6 : 1.0) * (tgt.jam > 0 ? 0.4 : 1.0);
      e.detect += rate * dt;
      if (e.detect >= 1 && e.state != 2) {
        alertEnemy(e, tgt.x, tgt.y);
      }
      if (e.state == 2) {
        e.lastSeenX = tgt.x;
        e.lastSeenY = tgt.y;
        e.alertT = 9;
      }
    } else {
      e.detect = math.max(0, e.detect - 0.28 * dt);
    }

    // movement and behavior
    if (e.state == 2) {
      if (canSee && tgt != null) {
        final double want = math.atan2(tgt.y - e.y, tgt.x - e.x);
        final double diffA = angDiff(want, e.ang);
        e.ang += diffA.clamp(-6 * dt, 6 * dt);
        if (td > d.range * 0.6) {
          _steer(e, tgt.x, tgt.y, mobSpeed, dt);
        } else if (td < d.range * 0.28) {
          _steer(e, e.x - math.cos(want) * 60, e.y - math.sin(want) * 60, mobSpeed * 0.7, dt);
        } else {
          final double side = (math.sin(time * 0.8 + e.id) > 0) ? 1 : -1;
          moveMob(e, -math.sin(want) * side * mobSpeed * 0.6 * dt, math.cos(want) * side * mobSpeed * 0.6 * dt,
              13 * d.size);
        }
        if (td < d.range && diffA.abs() < 0.25 && e.fireT <= 0) {
          _enemyShoot(e, d, tgt.x, tgt.y);
        }
      } else {
        final Offset? step = _flowStep(e.x, e.y);
        if (step != null) {
          _steer(e, step.dx, step.dy, mobSpeed, dt);
          final double want = math.atan2(step.dy - e.y, step.dx - e.x);
          e.ang += angDiff(want, e.ang).clamp(-5 * dt, 5 * dt);
        } else {
          _steer(e, e.lastSeenX, e.lastSeenY, mobSpeed, dt);
        }
        e.alertT -= dt;
        if (e.alertT <= 0) {
          e.state = 1;
          e.ix = e.lastSeenX;
          e.iy = e.lastSeenY;
          e.invT = 6;
          e.detect = 0.4;
        }
      }
    } else if (e.state == 1) {
      e.invT -= dt;
      final double dx = e.ix - e.x, dy = e.iy - e.y;
      final double dist = math.sqrt(dx * dx + dy * dy);
      if (dist > 18 && e.waitT <= 0) {
        _steer(e, e.ix, e.iy, mobSpeed * 0.8, dt);
        e.ang += angDiff(math.atan2(dy, dx), e.ang).clamp(-4 * dt, 4 * dt);
      } else {
        e.waitT += dt;
        e.ang += dt * 1.6 * (e.id.isEven ? 1 : -1);
        if (e.waitT > 2.2) {
          e.state = 0;
          e.waitT = 0;
          e.detect = 0;
          e.baseAng = e.ang;
        }
      }
      if (e.invT <= 0) {
        e.state = 0;
        e.waitT = 0;
        e.detect = 0;
      }
    } else {
      if (e.patrol.length > 1) {
        final Offset tp = e.patrol[e.pi];
        final double dx = tp.dx - e.x, dy = tp.dy - e.y;
        final double dist = math.sqrt(dx * dx + dy * dy);
        if (dist < 10) {
          e.pi += e.pdir;
          if (e.pi >= e.patrol.length) {
            e.pdir = -1;
            e.pi = e.patrol.length - 2;
          } else if (e.pi < 0) {
            e.pdir = 1;
            e.pi = 1;
          }
        } else {
          _steer(e, tp.dx, tp.dy, mobSpeed * 0.5, dt);
          e.ang += angDiff(math.atan2(dy, dx), e.ang).clamp(-3 * dt, 3 * dt);
        }
        // stuck handling
        e.stuckT += dt;
        if (e.stuckT > 2) {
          final double mx = e.x - e.stuckX, my = e.y - e.stuckY;
          if (mx * mx + my * my < 25 && !e.seen) {
            e.x = tp.dx;
            e.y = tp.dy;
          }
          e.stuckX = e.x;
          e.stuckY = e.y;
          e.stuckT = 0;
        }
      } else {
        e.ang = e.baseAng + math.sin(time * 0.7 + e.id) * 1.0;
      }
    }
  }

  // ------------------------------------------------------------ traps
  List<Mob> _mobs() {
    final List<Mob> l = [];
    for (final PlayerE p in players) {
      if (!p.down) l.add(p);
    }
    for (final EnemyE e in enemies) {
      if (!e.dead) l.add(e);
    }
    return l;
  }

  void _dmgMob(Mob m, double dmg, double fx, double fy, {double stun = 0, double root = 0}) {
    if (m is PlayerE) {
      hurtPlayer(m, dmg);
      if (stun > 0 && m.phase <= 0) m.stun = math.max(m.stun, stun);
      if (root > 0 && m.phase <= 0) m.root = math.max(m.root, root);
    } else if (m is EnemyE) {
      if (dmg > 0) damageEnemy(m, dmg, -3, 3, fx: fx, fy: fy);
      if (stun > 0) m.stun = math.max(m.stun, stun);
      if (root > 0) m.root = math.max(m.root, root);
    }
  }

  bool _phased(Mob m) => m is PlayerE && m.phase > 0;

  void _updateTraps(double dt) {
    List<Mob>? mobs;
    for (final TrapE t in traps) {
      final TrapDef d = kTraps[t.def];
      if (t.used && d.arch == 2) continue;
      bool near = false;
      for (final PlayerE p in players) {
        final double dx = p.x - t.x, dy = p.y - t.y;
        if (dx * dx + dy * dy < 1500 * 1500) near = true;
      }
      if (!near) continue;
      mobs ??= _mobs();
      t.timer += dt;
      t.hitCd -= dt;
      if (t.disabled > 0) {
        t.disabled -= dt;
        t.active = false;
        continue;
      }
      final double ph = d.period > 0 ? t.timer % d.period : 0;
      switch (d.arch) {
        case 0: // spikes
          {
            final bool a = ph < d.on;
            if (a && !t.active) emit(['s', 'trap', t.x, t.y]);
            t.active = a;
            if (a) {
              for (final Mob m in mobs) {
                if (_phased(m)) continue;
                final double dx = m.x - t.x, dy = m.y - t.y;
                if (dx * dx + dy * dy < d.radius * d.radius) _dmgMob(m, d.dmg / d.on * dt, t.x, t.y);
              }
            }
            break;
          }
        case 1: // laser
          {
            final bool a = d.period <= 0 || ph < d.on;
            t.active = a;
            if (!a) break;
            final double hx = math.cos(t.ang) * t.len / 2, hy = math.sin(t.ang) * t.len / 2;
            bool touched = false;
            for (final Mob m in mobs) {
              if (_phased(m)) continue;
              final double dx = m.x - t.x, dy = m.y - t.y;
              final double l2 = hx * hx * 4 + hy * hy * 4;
              double u = ((dx + hx) * hx * 2 + (dy + hy) * hy * 2) / l2;
              u = u.clamp(0.0, 1.0);
              final double cx = t.x - hx + hx * 2 * u - m.x, cy = t.y - hy + hy * 2 * u - m.y;
              if (cx * cx + cy * cy < 11 * 11) {
                touched = true;
                if (t.hitCd <= 0) _dmgMob(m, d.dmg, t.x, t.y);
              }
            }
            if (touched && t.hitCd <= 0) {
              t.hitCd = 0.8;
              emit(['s', 'laser', t.x, t.y]);
              if (d.alarm) _alarm(t.x, t.y);
            }
            break;
          }
        case 2: // mine
          for (final Mob m in mobs) {
            if (_phased(m)) continue;
            final double dx = m.x - t.x, dy = m.y - t.y;
            if (dx * dx + dy * dy < 34 * 34) {
              t.used = true;
              explode(t.x, t.y, d.radius, d.dmg, -3, src: 3, hurtPlayers: true);
              break;
            }
          }
          break;
        case 3: // flame
          {
            final bool a = ph < d.on;
            if (a && !t.active) emit(['s', 'flame', t.x, t.y]);
            t.active = a;
            if (a) {
              final double cx = math.cos(t.ang), cy = math.sin(t.ang);
              for (final Mob m in mobs) {
                if (_phased(m)) continue;
                final double dx = m.x - t.x, dy = m.y - t.y;
                final double along = dx * cx + dy * cy;
                final double side = (-dx * cy + dy * cx).abs();
                if (along > 0 && along < d.radius && side < 26) {
                  _dmgMob(m, d.dmg * dt, t.x, t.y);
                  if (m is PlayerE) m.burn = 1.2;
                  if (m is EnemyE) m.burn = 1.5;
                }
              }
            }
            break;
          }
        case 4: // electric
          {
            final bool a = ph < d.on;
            if (a && !t.active) emit(['s', 'zap', t.x, t.y]);
            t.active = a;
            if (a) {
              for (final Mob m in mobs) {
                if (_phased(m)) continue;
                final double dx = m.x - t.x, dy = m.y - t.y;
                if (dx * dx + dy * dy < d.radius * d.radius) _dmgMob(m, d.dmg * dt, t.x, t.y, stun: 0.5);
              }
            }
            break;
          }
        case 5: // gas
          t.active = true;
          for (final Mob m in mobs) {
            if (_phased(m)) continue;
            final double dx = m.x - t.x, dy = m.y - t.y;
            if (dx * dx + dy * dy < d.radius * d.radius) {
              m.slow = math.min(m.slow, 0.6);
              _dmgMob(m, d.dmg * dt, t.x, t.y);
            }
          }
          break;
        case 6: // saw
          {
            t.active = true;
            final Offset sp = trapDynPos(t);
            for (final Mob m in mobs) {
              if (_phased(m)) continue;
              final double dx = m.x - sp.dx, dy = m.y - sp.dy;
              if (dx * dx + dy * dy < (d.radius + 12) * (d.radius + 12) && t.hitCd <= 0) {
                _dmgMob(m, d.dmg, sp.dx, sp.dy);
                t.hitCd = 0.5;
                emit(['s', 'saw', sp.dx, sp.dy]);
              }
            }
            break;
          }
        case 7: // turret
          {
            t.active = true;
            PlayerE? tg;
            double bd = d.radius * d.radius;
            for (final PlayerE p in players) {
              if (p.down) continue;
              if (p.cloak > 0) continue;
              final double dx = p.x - t.x, dy = p.y - t.y;
              final double dd = dx * dx + dy * dy;
              if (dd < bd && lv.los(t.x, t.y, p.x, p.y)) {
                bd = dd;
                tg = p;
              }
            }
            if (tg != null) {
              final double want = math.atan2(tg.y - t.y, tg.x - t.x);
              t.aim += angDiff(want, t.aim).clamp(-3 * dt, 3 * dt);
              t.cd2 -= dt;
              if (t.cd2 <= 0 && angDiff(want, t.aim).abs() < 0.2) {
                t.cd2 = d.period;
                final double a = t.aim + (rng.nextDouble() - 0.5) * (d.id == 14 ? 0.12 : 0.02);
                final Bullet b = Bullet(t.x + math.cos(a) * 20, t.y + math.sin(a) * 20, math.cos(a) * (d.id == 14 ? 750 : 950),
                    math.sin(a) * (d.id == 14 ? 750 : 950), d.dmg * diff.dmg, 1.2, -2);
                b.kind = 4;
                bullets.add(b);
                emit(['s', d.id == 14 ? 'shot1' : 'shot6', t.x, t.y]);
              }
            }
            break;
          }
        case 8: // crusher
          {
            t.active = ph > d.period - 0.35;
            if (ph < 0.3) t.cd2 = 0;
            if (t.active && t.cd2 == 0) {
              t.cd2 = 1;
              emit(['s', 'press', t.x, t.y]);
              if (lv.solidAt(t.x, t.y) == false) {
                for (final Mob m in mobs) {
                  if (_phased(m)) continue;
                  final double dx = m.x - t.x, dy = m.y - t.y;
                  if (dx * dx + dy * dy < d.radius * d.radius) _dmgMob(m, d.dmg, t.x, t.y, stun: 0.8);
                }
              }
              shake = math.min(10, shake + 4);
            }
            break;
          }
        case 9: // oil
          t.active = true;
          for (final Mob m in mobs) {
            final double dx = m.x - t.x, dy = m.y - t.y;
            if (dx * dx + dy * dy < d.radius * d.radius) m.slow = math.min(m.slow, 0.5);
          }
          break;
        case 10: // magnet / repel
          {
            t.active = true;
            final bool repel = d.id == 21;
            for (final Mob m in mobs) {
              if (_phased(m)) continue;
              final double dx = t.x - m.x, dy = t.y - m.y;
              final double dist = math.sqrt(dx * dx + dy * dy);
              if (dist < d.radius && dist > 1) {
                final double f = (1 - dist / d.radius) * (repel ? -170 : 150);
                moveMob(m, dx / dist * f * dt, dy / dist * f * dt, 12);
                if (!repel && dist < 26) _dmgMob(m, d.dmg * dt, t.x, t.y);
              }
            }
            break;
          }
        case 11: // alarm
          for (final PlayerE p in players) {
            if (p.down || p.phase > 0) continue;
            final double dx = p.x - t.x, dy = p.y - t.y;
            if (dx * dx + dy * dy < d.radius * d.radius && t.hitCd <= 0) {
              t.hitCd = d.period;
              t.cd2 = 1;
              _alarm(t.x, t.y);
            }
          }
          t.active = t.hitCd > d.period - 1.5;
          break;
        case 12: // bear trap
          {
            if (t.cd2 > 0) {
              t.cd2 -= dt;
              t.active = true;
            } else {
              t.active = false;
              for (final Mob m in mobs) {
                if (_phased(m)) continue;
                final double dx = m.x - t.x, dy = m.y - t.y;
                if (dx * dx + dy * dy < d.radius * d.radius) {
                  t.cd2 = d.period;
                  emit(['s', 'trap', t.x, t.y]);
                  _dmgMob(m, d.dmg, t.x, t.y, root: d.on);
                  break;
                }
              }
            }
            break;
          }
        case 13: // stun pulse
          {
            final bool a = ph < 0.5;
            if (a && !t.active) {
              emit(['s', 'zap', t.x, t.y]);
              for (final Mob m in mobs) {
                if (_phased(m)) continue;
                final double dx = m.x - t.x, dy = m.y - t.y;
                if (dx * dx + dy * dy < d.radius * d.radius) _dmgMob(m, d.dmg, t.x, t.y, stun: d.on);
              }
            }
            t.active = a;
            break;
          }
        case 14: // conveyor
          {
            t.active = true;
            final double a = d.id == 29 ? t.timer * 0.8 : t.ang;
            for (final Mob m in mobs) {
              final double dx = m.x - t.x, dy = m.y - t.y;
              if (dx * dx + dy * dy < d.radius * d.radius) {
                moveMob(m, math.cos(a) * 130 * dt, math.sin(a) * 130 * dt, 12);
              }
            }
            break;
          }
      }
    }
  }

  void _alarm(double x, double y) {
    emit(['s', 'alert', x, y]);
    ghost = false;
    for (final EnemyE e in enemies) {
      if (e.dead) continue;
      final double dx = e.x - x, dy = e.y - y;
      if (dx * dx + dy * dy < 900 * 900) {
        e.state = 2;
        e.alertT = 8;
        e.detect = 1;
        final PlayerE? p = local;
        e.lastSeenX = p?.x ?? x;
        e.lastSeenY = p?.y ?? y;
      }
    }
  }

  // ------------------------------------------------------------ campaign
  int _campaignTimer = 0;
  void _updateCampaign() {
    // enemies are counted on host only
    if (lv.objective == 1 && !exitOpen && enemies.isEmpty) {
      exitOpen = true;
      emit(['m', 'AREA CLEARED - REACH THE EXIT']);
    }
    if (exitOpen) {
      for (final PlayerE p in players) {
        if (p.down) continue;
        final double dx = p.x - lv.exit.dx, dy = p.y - lv.exit.dy;
        if (dx * dx + dy * dy < 55 * 55) {
          state = 1;
          Audio.I.sfx('victory');
          break;
        }
      }
    }
    _campaignTimer++;
  }

  String get objectiveText {
    if (cfg.mode == 1) return 'SURVIVE - WAVE $wave';
    if (lv.objective == 0) return 'REACH THE EXTRACTION GATE';
    if (lv.objective == 1) return exitOpen ? 'REACH THE EXTRACTION GATE' : 'ELIMINATE ALL ROBOTS ($enemiesAlive left)';
    return exitOpen ? 'REACH THE EXTRACTION GATE' : 'DESTROY REACTOR CORES ($coresLeft left)';
  }

  // ------------------------------------------------------------ endless
  void _updateEndless(double dt) {
    if (waveT > 0) {
      waveT -= dt;
      if (waveT <= 0) _startWave();
      return;
    }
    if (spawnLeft > 0) {
      spawnT -= dt;
      if (spawnT <= 0 && enemies.length < 45) {
        spawnT = 0.4;
        _spawnWaveEnemy();
        spawnLeft--;
      }
    } else if (enemies.isEmpty) {
      emit(['w', wave]);
      score += wave * 50;
      waveT = 6;
      // top up supplies
      for (final PlayerE p in players) {
        if (!p.down) {
          p.hp = math.min(p.maxHp, p.hp + p.maxHp * 0.25);
          p.reserve += (p.wpn.p['mag']! * 1.5 * p.ammoMul).round();
          p.throwCount += 1;
        } else {
          p.down = false;
          p.hp = p.maxHp * 0.5;
        }
      }
    }
  }

  void _startWave() {
    wave++;
    spawnLeft = math.min(70, 5 + wave * 2 + (wave ~/ 5) * 3);
    spawnT = 0;
    emit(['m', 'WAVE $wave INCOMING']);
    Audio.I.sfx('wave');
    if (wave % 5 == 0) {
      final Offset p = _spawnPoint();
      final EnemyE b = _makeEnemy(wave % 10 == 0 ? 7 : 6, p.dx, p.dy, 0, [p], 1 + wave * 0.05);
      b.state = 2;
      b.alertT = 12;
      enemies.add(b);
      emit(['m', 'BOSS INCOMING: ${kEnemies[b.type].name}']);
    }
  }

  Offset _spawnPoint() {
    Offset best = lv.randomFloor(rng);
    for (int i = 0; i < 14; i++) {
      final Offset c = lv.randomFloor(rng);
      bool ok = true;
      for (final PlayerE p in players) {
        final double dx = p.x - c.dx, dy = p.y - c.dy;
        final double d = math.sqrt(dx * dx + dy * dy);
        if (d < 600 || d > 1700 || lv.los(p.x, p.y, c.dx, c.dy) && d < 900) ok = false;
      }
      if (ok) return c;
      best = c;
    }
    return best;
  }

  void _spawnWaveEnemy() {
    final Offset p = _spawnPoint();
    final int type = pickEnemyType(rng, lv.theme, math.min(1.0, wave / 30.0));
    final EnemyE e = _makeEnemy(type, p.dx, p.dy, rng.nextDouble() * 6.28, [p], 1 + wave * 0.035);
    if (rng.nextDouble() < 0.7) {
      e.state = 2;
      e.alertT = 12;
      final PlayerE? t = local;
      e.lastSeenX = t?.x ?? p.dx;
      e.lastSeenY = t?.y ?? p.dy;
    } else {
      e.state = 1;
      e.invT = 12;
      final PlayerE? t = local;
      e.ix = t?.x ?? p.dx;
      e.iy = t?.y ?? p.dy;
    }
    enemies.add(e);
  }

  // ------------------------------------------------------------ rewards
  int starsEarned() {
    if (state != 1) return 0;
    int s = 1;
    final double par = 90 + cfg.stageCount * 2.0 + lv.rooms.length * 6.0;
    if (time < par) s++;
    if (alerts <= 2) s++;
    return s;
  }

  // ------------------------------------------------------------ network
  Map<String, dynamic> snapshot() {
    final List<List<dynamic>> pl = [];
    for (final PlayerE p in players) {
      int flags = 0;
      if (p.crouch) flags |= 1;
      if (p.down) flags |= 2;
      if (p.cloak > 0) flags |= 4;
      if (p.barrier > 0) flags |= 8;
      if (p.phase > 0) flags |= 16;
      if (p.berserk > 0 || p.overclock > 0) flags |= 32;
      if (p.dashT > 0) flags |= 64;
      pl.add([p.id, _r1(p.x), _r1(p.y), double.parse(p.ang.toStringAsFixed(2)), p.hp.round(), p.maxHp.round(), flags,
          p.mag, p.reserve, p.kills, _r1(p.abilityCd), _r1(p.gadgetCd), p.throwCount, _r1(p.reviveProg), _r1(p.reloadT < 0 ? 0 : p.reloadT)]);
    }
    final List<List<dynamic>> en = [];
    for (final EnemyE e in enemies) {
      if (e.dead || !e.seen) continue;
      en.add([e.id, e.type, _r1(e.x), _r1(e.y), double.parse(e.ang.toStringAsFixed(2)),
          double.parse((e.hp / e.maxHp).toStringAsFixed(2)), e.state, (e.detect * 100).round(),
          (e.stun > 0 ? 1 : 0) | (e.burn > 0 ? 2 : 0)]);
    }
    final List<List<dynamic>> bu = [];
    for (final Bullet b in bullets) {
      bu.add([_r1(b.x), _r1(b.y), b.vx.round(), b.vy.round(), b.kind, b.owner >= 0 ? 1 : 0]);
    }
    final List<List<dynamic>> tr = [];
    for (final TrapE t in traps) {
      tr.add([double.parse(t.timer.toStringAsFixed(2)), (t.active ? 1 : 0) | (t.used ? 2 : 0) | (t.disabled > 0 ? 4 : 0),
          double.parse(t.aim.toStringAsFixed(2))]);
    }
    final List<List<dynamic>> dp = [];
    for (final Deployable d in deploys) {
      dp.add([d.kind, _r1(d.x), _r1(d.y), d.r.round(), double.parse(d.ang.toStringAsFixed(2)), _r1(d.life)]);
    }
    final List<List<dynamic>> th = [];
    for (final Thrown t in thrownList) {
      th.add([_r1(t.sx), _r1(t.sy), _r1(t.tx), _r1(t.ty), double.parse((t.t / t.total).toStringAsFixed(2)), t.type]);
    }
    final List<List<dynamic>> pk = [];
    for (final Pickup k in pickups) {
      pk.add([_r1(k.x), _r1(k.y), k.type]);
    }
    final List<dynamic> co = cores.map((CoreE c) => c.hp.round()).toList();
    final Map<String, dynamic> m = {
      't': 'st', 'tm': _r1(time), 'ss': state, 'w': wave, 'wt': _r1(waveT), 'sc': score, 'al': alerts,
      'ea': enemies.length, 'ex': exitOpen, 'cl': coresLeft, 'rd': _r1(radarT), 'kl': kills,
      'p': pl, 'e': en, 'b': bu, 'tr': tr, 'd': dp, 'th': th, 'pk': pk, 'co': co,
      'ev': List<List<dynamic>>.from(events),
    };
    events.clear();
    return m;
  }

  void applySnapshot(Map m) {
    time = (m['tm'] as num).toDouble();
    final int ns = m['ss'] as int;
    if (ns != state) {
      state = ns;
      Audio.I.sfx(ns == 1 ? 'victory' : 'gameover');
    }
    wave = m['w'] as int;
    waveT = (m['wt'] as num).toDouble();
    score = m['sc'] as int;
    alerts = m['al'] as int;
    enemiesAlive = m['ea'] as int;
    exitOpen = m['ex'] as bool;
    coresLeft = m['cl'] as int;
    radarT = (m['rd'] as num).toDouble();
    kills = m['kl'] as int;
    for (final dynamic pe in m['p'] as List) {
      final List l = pe as List;
      final PlayerE? p = playerById(l[0] as int);
      if (p == null) continue;
      p.tx = (l[1] as num).toDouble();
      p.ty = (l[2] as num).toDouble();
      p.ang = (l[3] as num).toDouble();
      p.hp = (l[4] as num).toDouble();
      p.maxHp = (l[5] as num).toDouble();
      final int fl = l[6] as int;
      p.crouch = fl & 1 != 0;
      p.down = fl & 2 != 0;
      p.cloak = fl & 4 != 0 ? 1.0 : 0.0;
      p.barrier = fl & 8 != 0 ? 1.0 : 0.0;
      p.phase = fl & 16 != 0 ? 1.0 : 0.0;
      p.overclock = fl & 32 != 0 ? 1.0 : 0.0;
      p.dashT = fl & 64 != 0 ? 1.0 : 0.0;
      p.mag = l[7] as int;
      p.reserve = l[8] as int;
      p.kills = l[9] as int;
      p.abilityCd = (l[10] as num).toDouble();
      p.gadgetCd = (l[11] as num).toDouble();
      p.throwCount = l[12] as int;
      p.reviveProg = (l[13] as num).toDouble();
      p.reloadT = (l[14] as num).toDouble();
    }
    final Set<int> seen = {};
    for (final dynamic ee in m['e'] as List) {
      final List l = ee as List;
      final int id = l[0] as int;
      seen.add(id);
      EnemyE? e;
      for (final EnemyE o in enemies) {
        if (o.id == id) {
          e = o;
          break;
        }
      }
      if (e == null) {
        e = EnemyE(id, l[1] as int);
        e.x = (l[2] as num).toDouble();
        e.y = (l[3] as num).toDouble();
        enemies.add(e);
      }
      e.tx = (l[2] as num).toDouble();
      e.ty = (l[3] as num).toDouble();
      e.ang = (l[4] as num).toDouble();
      e.maxHp = 1;
      e.hp = (l[5] as num).toDouble();
      e.state = l[6] as int;
      e.detect = (l[7] as int) / 100.0;
      e.stun = (l[8] as int) & 1 != 0 ? 1.0 : 0.0;
      e.burn = (l[8] as int) & 2 != 0 ? 1.0 : 0.0;
      e.seen = true;
    }
    enemies.removeWhere((EnemyE e) => !seen.contains(e.id));
    bullets.clear();
    for (final dynamic be in m['b'] as List) {
      final List l = be as List;
      final Bullet b = Bullet((l[0] as num).toDouble(), (l[1] as num).toDouble(), (l[2] as num).toDouble(),
          (l[3] as num).toDouble(), 0, 1, (l[5] as int) == 1 ? 0 : -1);
      b.kind = l[4] as int;
      bullets.add(b);
    }
    final List trs = m['tr'] as List;
    for (int i = 0; i < trs.length && i < traps.length; i++) {
      final List l = trs[i] as List;
      traps[i].timer = (l[0] as num).toDouble();
      final int f = l[1] as int;
      traps[i].active = f & 1 != 0;
      traps[i].used = f & 2 != 0;
      traps[i].disabled = f & 4 != 0 ? 1.0 : 0.0;
      traps[i].aim = (l[2] as num).toDouble();
    }
    deploys.clear();
    for (final dynamic de in m['d'] as List) {
      final List l = de as List;
      final Deployable d = Deployable(l[0] as int, (l[1] as num).toDouble(), (l[2] as num).toDouble(),
          (l[3] as num).toDouble(), (l[5] as num).toDouble(), 0);
      d.ang = (l[4] as num).toDouble();
      deploys.add(d);
    }
    thrownList.clear();
    for (final dynamic te in m['th'] as List) {
      final List l = te as List;
      final Thrown t = Thrown((l[0] as num).toDouble(), (l[1] as num).toDouble(), (l[2] as num).toDouble(),
          (l[3] as num).toDouble(), 1, l[5] as int, 0, 0, 0, 0);
      t.t = (l[4] as num).toDouble();
      thrownList.add(t);
    }
    pickups.clear();
    for (final dynamic ke in m['pk'] as List) {
      final List l = ke as List;
      pickups.add(Pickup((l[0] as num).toDouble(), (l[1] as num).toDouble(), l[2] as int));
    }
    final List co = m['co'] as List;
    for (int i = 0; i < co.length && i < cores.length; i++) {
      cores[i].hp = (co[i] as num).toDouble();
    }
    for (final dynamic ev in m['ev'] as List) {
      handleEvent(List<dynamic>.from(ev as List));
    }
  }
}
