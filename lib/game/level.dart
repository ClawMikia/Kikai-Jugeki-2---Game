import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import '../data/enemies.dart';
import '../data/traps_data.dart';

class Room {
  final int x, y, w, h;
  Room(this.x, this.y, this.w, this.h);
  int get cx => x + w ~/ 2;
  int get cy => y + h ~/ 2;
}

class EnemySpawn {
  double x, y, ang;
  int type;
  List<Offset> patrol;
  EnemySpawn(this.x, this.y, this.ang, this.type, this.patrol);
}

class TrapSpawn {
  int def;
  double x, y, ang, len;
  TrapSpawn(this.def, this.x, this.y, this.ang, this.len);
}

class PickupSpawn {
  double x, y;
  int type; // 0 ammo, 1 repair, 2 credits, 3 throwable, 4 xp chip
  PickupSpawn(this.x, this.y, this.type);
}

/// Tiles: 0 floor, 1 wall, 2 crate (blocks movement and bullets)
class Level {
  static const double ts = 40.0;
  final int w, h;
  final Uint8List t;
  Level(this.w, this.h) : t = Uint8List(w * h)..fillRange(0, w * h, 1);

  final List<Room> rooms = [];
  final List<List<Offset>> conns = [];
  int theme = 0;
  int objective = 0; // 0 reach exit, 1 eliminate all, 2 destroy cores
  Offset spawn = Offset.zero;
  Offset exit = Offset.zero;
  final List<EnemySpawn> enemies = [];
  final List<TrapSpawn> traps = [];
  final List<PickupSpawn> pickups = [];
  final List<Offset> cores = [];
  bool arena = false;

  double get pw => w * ts;
  double get ph => h * ts;

  bool isSolidT(int tx, int ty) {
    if (tx < 0 || ty < 0 || tx >= w || ty >= h) return true;
    final int v = t[ty * w + tx];
    return v == 1 || v == 2;
  }

  bool solidAt(double x, double y) => isSolidT((x / ts).floor(), (y / ts).floor());

  bool los(double x0, double y0, double x1, double y1) {
    final double dx = x1 - x0, dy = y1 - y0;
    final double dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 1) return true;
    final int steps = (dist / 14).ceil();
    for (int i = 1; i < steps; i++) {
      final double f = i / steps;
      if (solidAt(x0 + dx * f, y0 + dy * f)) return false;
    }
    return true;
  }

  double castRay(double x, double y, double a, double maxLen) {
    final double cx = math.cos(a), cy = math.sin(a);
    double d = 0;
    while (d < maxLen) {
      d += 10;
      if (solidAt(x + cx * d, y + cy * d)) return d - 5;
    }
    return maxLen;
  }

  Offset randomFloor(math.Random r) {
    for (int i = 0; i < 400; i++) {
      final int tx = 2 + r.nextInt(w - 4), ty = 2 + r.nextInt(h - 4);
      if (!isSolidT(tx, ty)) return Offset(tx * ts + ts / 2, ty * ts + ts / 2);
    }
    return spawn;
  }

  /// Flood-fill distance field (tile units); -1 if unreachable.
  Int32List flood(List<Offset> sources) {
    final Int32List dist = Int32List(w * h)..fillRange(0, w * h, -1);
    final List<int> q = [];
    for (final Offset s in sources) {
      final int tx = (s.dx / ts).floor(), ty = (s.dy / ts).floor();
      if (tx < 0 || ty < 0 || tx >= w || ty >= h) continue;
      final int i = ty * w + tx;
      if (isSolidT(tx, ty) || dist[i] >= 0) continue;
      dist[i] = 0;
      q.add(i);
    }
    int head = 0;
    while (head < q.length) {
      final int i = q[head++];
      final int x = i % w, y = i ~/ w;
      final int d = dist[i] + 1;
      void tryAdd(int nx, int ny) {
        if (isSolidT(nx, ny)) return;
        final int ni = ny * w + nx;
        if (dist[ni] >= 0) return;
        dist[ni] = d;
        q.add(ni);
      }

      tryAdd(x + 1, y);
      tryAdd(x - 1, y);
      tryAdd(x, y + 1);
      tryAdd(x, y - 1);
    }
    return dist;
  }
}

class _Leaf {
  int x, y, w, h;
  _Leaf(this.x, this.y, this.w, this.h);
}

class LevelGen {
  static void _split(_Leaf l, math.Random r, int minSize, List<_Leaf> out, int depth) {
    final bool canX = l.w >= minSize * 2 + 2;
    final bool canY = l.h >= minSize * 2 + 2;
    if ((!canX && !canY) || depth > 7) {
      out.add(l);
      return;
    }
    bool splitX;
    if (canX && !canY) {
      splitX = true;
    } else if (!canX && canY) {
      splitX = false;
    } else if (l.w > l.h * 1.25) {
      splitX = true;
    } else if (l.h > l.w * 1.25) {
      splitX = false;
    } else {
      splitX = r.nextBool();
    }
    if (splitX) {
      final int s = minSize + r.nextInt(l.w - minSize * 2 + 1);
      _split(_Leaf(l.x, l.y, s, l.h), r, minSize, out, depth + 1);
      _split(_Leaf(l.x + s, l.y, l.w - s, l.h), r, minSize, out, depth + 1);
    } else {
      final int s = minSize + r.nextInt(l.h - minSize * 2 + 1);
      _split(_Leaf(l.x, l.y, l.w, s), r, minSize, out, depth + 1);
      _split(_Leaf(l.x, l.y + s, l.w, l.h - s), r, minSize, out, depth + 1);
    }
  }

  static void _carveRect(Level lv, int x0, int y0, int x1, int y1) {
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        if (x > 0 && y > 0 && x < lv.w - 1 && y < lv.h - 1) lv.t[y * lv.w + x] = 0;
      }
    }
  }

  static void _connect(Level lv, Room a, Room b, int cw) {
    final int lo = -(cw ~/ 2), hi = (cw - 1) ~/ 2;
    final int x0 = math.min(a.cx, b.cx), x1 = math.max(a.cx, b.cx);
    _carveRect(lv, x0, a.cy + lo, x1, a.cy + hi);
    final int y0 = math.min(a.cy, b.cy), y1 = math.max(a.cy, b.cy);
    _carveRect(lv, b.cx + lo, y0, b.cx + hi, y1);
    const double ts = Level.ts;
    lv.conns.add([
      Offset(a.cx * ts + ts / 2, a.cy * ts + ts / 2),
      Offset(b.cx * ts + ts / 2, a.cy * ts + ts / 2),
      Offset(b.cx * ts + ts / 2, b.cy * ts + ts / 2),
    ]);
  }

  static Offset _ctr(Room r) => Offset(r.cx * Level.ts + Level.ts / 2, r.cy * Level.ts + Level.ts / 2);

  static Level campaign(int mapIndex, int stage, int stageCount, double countMul) {
    final int seed = mapIndex * 100003 + stage * 7919 + 17;
    final math.Random r = math.Random(seed);
    final double prog = (stage - 1) / math.max(1, stageCount - 1);
    final int w = 96 + r.nextInt(40) + (mapIndex ~/ 5) * 2;
    final int h = 96 + r.nextInt(40) + (stage % 7) * 2;
    final Level lv = Level(w, h);
    lv.theme = mapIndex % 6;
    const double ts = Level.ts;

    final List<_Leaf> leaves = [];
    _split(_Leaf(2, 2, w - 4, h - 4), r, 15, leaves, 0);
    final int cw = (stage % 2 == 0) ? 3 : 4;

    for (final _Leaf l in leaves) {
      final int rw = 8 + r.nextInt(math.max(1, l.w - 12));
      final int rh = 8 + r.nextInt(math.max(1, l.h - 12));
      final int rx = l.x + 2 + r.nextInt(math.max(1, l.w - rw - 3));
      final int ry = l.y + 2 + r.nextInt(math.max(1, l.h - rh - 3));
      final Room room = Room(rx, ry, rw, rh);
      lv.rooms.add(room);
      _carveRect(lv, rx, ry, rx + rw - 1, ry + rh - 1);
    }
    for (int i = 0; i < lv.rooms.length - 1; i++) {
      _connect(lv, lv.rooms[i], lv.rooms[i + 1], cw);
    }
    for (int i = 0; i < lv.rooms.length - 3; i++) {
      if (r.nextDouble() < 0.18) {
        _connect(lv, lv.rooms[i], lv.rooms[i + 2 + r.nextInt(2)], cw);
      }
    }

    lv.spawn = _ctr(lv.rooms.first);
    lv.exit = _ctr(lv.rooms.last);

    // decoration lattice (never touches the room center cross, so patrol lines stay clear)
    final int deco = (mapIndex + stage) % 3;
    for (int ri = 0; ri < lv.rooms.length; ri++) {
      final Room rm = lv.rooms[ri];
      if (ri == 0 || ri == lv.rooms.length - 1) continue;
      for (int ty = rm.y + 2; ty < rm.y + rm.h - 2; ty++) {
        for (int tx = rm.x + 2; tx < rm.x + rm.w - 2; tx++) {
          if (tx % 4 != 0 || ty % 4 != 0) continue;
          if ((tx - rm.cx).abs() <= 2 || (ty - rm.cy).abs() <= 2) continue;
          if (lv.t[ty * w + tx] != 0) continue;
          final double p = r.nextDouble();
          if (p < 0.55) {
            lv.t[ty * w + tx] = deco == 1 ? 1 : 2;
            if (deco == 2 && p < 0.2 && tx + 1 < rm.x + rm.w - 2 && lv.t[ty * w + tx + 1] == 0) {
              lv.t[ty * w + tx + 1] = 1;
              if (tx + 2 < rm.x + rm.w - 2 && (tx + 2 - rm.cx).abs() > 2) lv.t[ty * w + tx + 2] = 1;
            }
          }
        }
      }
    }

    // ensure exit reachable
    final Int32List dist = lv.flood([lv.spawn]);
    final int ei = (lv.exit.dy / ts).floor() * w + (lv.exit.dx / ts).floor();
    if (dist[ei] < 0) {
      _connect(lv, lv.rooms.first, lv.rooms.last, 4);
    }

    // objective
    lv.objective = stage % 3 == 1 ? 0 : (stage % 3 == 2 ? 1 : 2);
    if (lv.objective == 2) {
      for (final double f in [0.3, 0.55, 0.8]) {
        final int idx = (lv.rooms.length * f).floor().clamp(1, lv.rooms.length - 2);
        lv.cores.add(_ctr(lv.rooms[idx]));
      }
    }

    // enemies
    final int total = math.min(90, ((10 + prog * 38 + mapIndex * 0.5) * countMul).round());
    for (int i = 0; i < total; i++) {
      final int ri = 1 + r.nextInt(lv.rooms.length - 1);
      final Room rm = lv.rooms[ri];
      final int type = pickEnemyType(r, lv.theme, prog);
      if (r.nextDouble() < 0.55) {
        // patrol along the free center cross
        final double span = (rm.w ~/ 2 - 2).toDouble();
        final double ex = _ctr(rm).dx + (r.nextDouble() * 2 - 1) * span * ts;
        final double ey = _ctr(rm).dy;
        final List<Offset> path = [Offset(ex, ey), _ctr(rm)];
        if (ri + 1 < lv.rooms.length) {
          // find main connection index (rooms are connected in order, conns[ri] is ri -> ri+1 for early ones)
          final List<Offset>? c = _findConn(lv, rm, lv.rooms[ri + 1]);
          if (c != null) {
            path.add(c[1]);
            path.add(c[2]);
          }
        } else {
          final List<Offset>? c = _findConn(lv, lv.rooms[ri - 1], rm);
          if (c != null) {
            path.add(c[1]);
            path.add(c[0]);
          }
        }
        lv.enemies.add(EnemySpawn(ex, ey, r.nextDouble() * 6.28, type, path));
      } else {
        Offset p = lv.randomFloorInRoom(r, rm);
        lv.enemies.add(EnemySpawn(p.dx, p.dy, r.nextDouble() * 6.28, type, [p]));
      }
    }
    // final-stage boss
    if (stage == stageCount) {
      final Offset c = _ctr(lv.rooms.last);
      lv.enemies.add(EnemySpawn(c.dx + 80, c.dy, math.pi, mapIndex > 25 ? 7 : 6, [Offset(c.dx + 80, c.dy)]));
    }

    // traps (more kinds unlock as the story progresses)
    final int allowed = math.min(kTraps.length, 8 + (mapIndex * 0.45).round());
    final int trapCount = math.min(70, (6 + prog * 36 + mapIndex * 0.5).round());
    for (int i = 0; i < trapCount; i++) {
      final TrapDef def = kTraps[r.nextInt(allowed)];
      _placeTrap(lv, r, def, cw);
    }

    _scatterPickups(lv, r);
    return lv;
  }

  static List<Offset>? _findConn(Level lv, Room a, Room b) {
    final Offset ca = _ctr(a), cb = _ctr(b);
    for (final List<Offset> c in lv.conns) {
      if (c[0] == ca && c[2] == cb) return c;
    }
    return null;
  }

  static void _placeTrap(Level lv, math.Random r, TrapDef def, int cw) {
    const double ts = Level.ts;
    if (lv.conns.isNotEmpty && r.nextDouble() < 0.6) {
      final List<Offset> c = lv.conns[r.nextInt(lv.conns.length)];
      final bool horiz = r.nextBool();
      final Offset a = horiz ? c[0] : c[1];
      final Offset b = horiz ? c[1] : c[2];
      final double len = (b - a).distance;
      if (len < 14 * ts) return;
      final double f = 0.3 + r.nextDouble() * 0.4;
      final double x = a.dx + (b.dx - a.dx) * f, y = a.dy + (b.dy - a.dy) * f;
      if ((Offset(x, y) - lv.spawn).distance < 8 * ts) return;
      final double axis = horiz ? 0 : math.pi / 2;
      final double ang = axis + (_perp(def) ? math.pi / 2 : 0);
      lv.traps.add(TrapSpawn(def.id, x, y, ang, cw * ts));
    } else {
      final Room rm = lv.rooms[r.nextInt(lv.rooms.length)];
      final double x = (rm.x + 2 + r.nextInt(math.max(1, rm.w - 4))) * ts + ts / 2;
      final double y = (rm.y + 2 + r.nextInt(math.max(1, rm.h - 4))) * ts + ts / 2;
      if (lv.solidAt(x, y)) return;
      if ((Offset(x, y) - lv.spawn).distance < 8 * ts) return;
      lv.traps.add(TrapSpawn(def.id, x, y, r.nextInt(4) * math.pi / 2, 4 * ts));
    }
  }

  /// laser/alarm beams and crushers cross the corridor (perpendicular to its axis)
  static bool _perp(TrapDef d) => d.arch == 1 || d.arch == 13;

  static void _scatterPickups(Level lv, math.Random r) {
    for (int i = 1; i < lv.rooms.length; i++) {
      final Room rm = lv.rooms[i];
      for (int k = 0; k < 3; k++) {
        final double p = r.nextDouble();
        final Offset o = lv.randomFloorInRoom(r, rm);
        if (p < 0.20) {
          lv.pickups.add(PickupSpawn(o.dx, o.dy, 0));
        } else if (p < 0.33) {
          lv.pickups.add(PickupSpawn(o.dx, o.dy, 1));
        } else if (p < 0.55) {
          lv.pickups.add(PickupSpawn(o.dx, o.dy, 2));
        } else if (p < 0.62) {
          lv.pickups.add(PickupSpawn(o.dx, o.dy, 3));
        } else if (p < 0.67) {
          lv.pickups.add(PickupSpawn(o.dx, o.dy, 4));
        }
      }
    }
  }

  static Level arena(int seed) {
    final math.Random r = math.Random(seed);
    final Level lv = Level(130, 130);
    lv.arena = true;
    lv.theme = seed % 6;
    const double ts = Level.ts;
    _carveRect(lv, 3, 3, 126, 126);
    for (int ty = 6; ty < 124; ty++) {
      for (int tx = 6; tx < 124; tx++) {
        if ((tx - 65).abs() < 8 && (ty - 65).abs() < 8) continue;
        if (tx % 5 == 0 && ty % 5 == 0 && r.nextDouble() < 0.5) {
          lv.t[ty * 130 + tx] = r.nextBool() ? 1 : 2;
        }
      }
    }
    for (int i = 0; i < 70; i++) {
      final int bx = 8 + r.nextInt(110), by = 8 + r.nextInt(110);
      if ((bx - 65).abs() < 11 && (by - 65).abs() < 11) continue;
      final bool hor = r.nextBool();
      final int len = 3 + r.nextInt(6);
      for (int k = 0; k < len; k++) {
        final int tx = bx + (hor ? k : 0), ty = by + (hor ? 0 : k);
        if (tx < 126 && ty < 126) lv.t[ty * 130 + tx] = 1;
      }
    }
    lv.spawn = const Offset(65 * ts + ts / 2, 65 * ts + ts / 2);
    lv.exit = lv.spawn;
    for (int i = 0; i < 40; i++) {
      final TrapDef def = kTraps[r.nextInt(kTraps.length)];
      final Offset p = lv.randomFloor(r);
      if ((p - lv.spawn).distance < 10 * ts) continue;
      lv.traps.add(TrapSpawn(def.id, p.dx, p.dy, r.nextInt(4) * math.pi / 2, 4 * ts));
    }
    for (int i = 0; i < 60; i++) {
      final Offset p = lv.randomFloor(r);
      final double q = r.nextDouble();
      lv.pickups.add(PickupSpawn(p.dx, p.dy, q < 0.35 ? 0 : q < 0.55 ? 1 : q < 0.9 ? 2 : 3));
    }
    return lv;
  }
}

extension LevelRoomPick on Level {
  Offset randomFloorInRoom(math.Random r, Room rm) {
    for (int i = 0; i < 30; i++) {
      final int tx = rm.x + 1 + r.nextInt(math.max(1, rm.w - 2));
      final int ty = rm.y + 1 + r.nextInt(math.max(1, rm.h - 2));
      if (!isSolidT(tx, ty)) return Offset(tx * Level.ts + Level.ts / 2, ty * Level.ts + Level.ts / 2);
    }
    return Offset(rm.cx * Level.ts + Level.ts / 2, rm.cy * Level.ts + Level.ts / 2);
  }
}
