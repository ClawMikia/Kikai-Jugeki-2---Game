import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../core/palette.dart';
import '../data/anims.dart';
import '../data/enemies.dart';
import '../data/traps_data.dart';
import 'level.dart';
import 'robot_paint.dart';
import 'sim.dart';
import 'sim_types.dart';

const List<Color> _themeColor = [KJ.lime, KJ.gold, KJ.maroon, KJ.lime, KJ.gold, KJ.maroon];
const List<double> _themeMix = [0.10, 0.09, 0.17, 0.08, 0.12, 0.15];

double _h(int x, int y) {
  int n = x * 374761393 + y * 668265263;
  n = (n ^ (n >> 13)) * 1274126177;
  n = n ^ (n >> 16);
  return (n & 0xFFFF) / 65535.0;
}

class GamePainter extends CustomPainter {
  final GameSim sim;
  final double camX, camY, zoom;
  final double clock;
  final int localId;
  GamePainter(this.sim, this.camX, this.camY, this.zoom, this.clock, this.localId, Listenable repaint)
      : super(repaint: repaint);

  final Paint _fill = Paint();
  final Paint _line = Paint()..style = PaintingStyle.stroke;
  final Paint _blur = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

  Level get lv => sim.lv;

  RobotLook _playerLook(PlayerE p) {
    final int c = p.camo % 3;
    final List<Color> base = [KJ.lime, KJ.gold, KJ.maroon];
    final Color body = KJ.mix(KJ.black, base[c], 0.55);
    final Color acc = base[(c + 1) % 3];
    final bool me = p.id == localId;
    return RobotLook(body, acc, me ? KJ.lime : KJ.gold, p.id % 3, 1.0, 26);
  }

  RobotLook _enemyLook(EnemyE e) {
    final EnemyDef d = kEnemies[e.type];
    Color visor;
    if (e.state == 2) {
      visor = KJ.mix(KJ.maroon, KJ.gold, 0.5 + 0.5 * math.sin(clock * 12));
    } else if (e.state == 1) {
      visor = KJ.gold;
    } else {
      visor = KJ.mix(KJ.gold, KJ.black, 0.4);
    }
    final Color body = d.boss ? KJ.mix(KJ.black, KJ.gold, 0.4) : KJ.mix(KJ.black, KJ.maroon, 0.62);
    final Color acc = d.boss ? KJ.maroon : (e.type % 2 == 0 ? KJ.gold : KJ.dark(KJ.lime, 0.2));
    return RobotLook(body, acc, visor, d.hat, d.size, d.id == 3 ? 38 : (d.id == 4 ? 32 : 26));
  }

  RobotLook _corpseLook(int type) {
    final EnemyDef d = kEnemies[type];
    final Color body = d.boss ? KJ.mix(KJ.black, KJ.gold, 0.4) : KJ.mix(KJ.black, KJ.maroon, 0.62);
    final Color acc = d.boss ? KJ.maroon : (type % 2 == 0 ? KJ.gold : KJ.dark(KJ.lime, 0.2));
    return RobotLook(body, acc, KJ.gold, d.hat, d.size, d.id == 3 ? 38 : 26).asDead();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, _fill..color = KJ.black);
    final double sx = (math.sin(sim.time * 90) * sim.shake) * 0.5;
    final double sy = (math.cos(sim.time * 77) * sim.shake) * 0.5;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(zoom);
    canvas.translate(-camX + sx, -camY + sy);
    final Rect view = Rect.fromCenter(center: Offset(camX, camY), width: size.width / zoom + 120, height: size.height / zoom + 120);

    _tiles(canvas, view);
    _decals(canvas, view);
    _exitAndCores(canvas, view);
    for (final TrapE t in sim.traps) {
      if (view.inflate(150).contains(Offset(t.x, t.y))) _trap(canvas, t);
    }
    _pickups(canvas, view);
    for (final Corpse c in sim.corpses) {
      if (!view.contains(Offset(c.x, c.y))) continue;
      final BodyPose bp = deathPose(c.style, 1, c.seed, c.away, c.ang);
      paintRobot(canvas, _corpseLook(c.etype), c.x, c.y, c.ang, pose: bp, shadow: false);
    }
    _deploys(canvas);
    _cones(canvas);
    for (final EnemyE e in sim.enemies) {
      if (!(e.seen || sim.radarT > 0)) continue;
      if (!view.contains(Offset(e.x, e.y))) continue;
      _enemy(canvas, e);
    }
    for (final DeathAnimE d in sim.deaths) {
      final BodyPose bp = deathPose(kStyles[d.anim.style], d.t, d.seed, d.away, d.ang);
      paintRobot(canvas, _corpseLook(d.etype).asLiving(d.t), d.x, d.y, d.ang, pose: bp);
      if (d.anim.style == 18) {
        _line
          ..color = KJ.gold
          ..strokeWidth = 3;
        canvas.drawLine(Offset(d.x + bp.wx - math.cos(d.away) * 24, d.y + bp.wy - math.sin(d.away) * 24),
            Offset(d.x + bp.wx + math.cos(d.away) * 24, d.y + bp.wy + math.sin(d.away) * 24), _line);
      }
      _killerFx(canvas, d);
    }
    for (final PlayerE p in sim.players) {
      _player(canvas, p);
    }
    for (final Thrown t in sim.thrownList) {
      final double f = (t.t / t.total).clamp(0.0, 1.0);
      final double x = t.sx + (t.tx - t.sx) * f, y = t.sy + (t.ty - t.sy) * f - math.sin(f * math.pi) * 40;
      canvas.drawCircle(Offset(x + 4, y + 8 + math.sin(f * math.pi) * 40), 5, _fill..color = KJ.black.withOpacity(0.4));
      canvas.drawCircle(Offset(x, y), 5, _fill..color = KJ.mix(KJ.gold, KJ.black, 0.2));
      canvas.drawCircle(Offset(x, y), 2.5, _fill..color = KJ.maroon);
    }

    _lighting(canvas, view);
    _bulletsAndParticles(canvas, view);
    canvas.restore();

    if (sim.flashA > 0.01) {
      canvas.drawRect(Offset.zero & size, _fill..color = KJ.mix(KJ.gold, KJ.maroon, 0.5).withOpacity(sim.flashA * 0.45));
    }
    // vignette
    final Rect r = Offset.zero & size;
    _fill.shader = RadialGradient(
      colors: [Colors.transparent, KJ.black.withOpacity(0.55)],
      stops: const [0.6, 1.0],
    ).createShader(r);
    canvas.drawRect(r, _fill);
    _fill.shader = null;
  }

  // ---------------------------------------------------------------- tiles
  void _tiles(Canvas c, Rect view) {
    const double ts = Level.ts;
    final int x0 = math.max(0, (view.left / ts).floor()), x1 = math.min(lv.w - 1, (view.right / ts).ceil());
    final int y0 = math.max(0, (view.top / ts).floor()), y1 = math.min(lv.h - 1, (view.bottom / ts).ceil());
    final int th = lv.theme % 6;
    final Color tc = _themeColor[th];
    final Color floorBase = KJ.mix(KJ.black, tc, _themeMix[th]);
    final Color wallBase = KJ.mix(KJ.dark(_themeColor[(th + 1) % 3 + 0], 0.3), KJ.black, 0.4);
    final Color wallTop = KJ.mix(KJ.black, _themeColor[(th + 2) % 3], 0.30);
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        final int tt = lv.t[y * lv.w + x];
        final Rect r = Rect.fromLTWH(x * ts, y * ts, ts + 0.6, ts + 0.6);
        final double v = _h(x, y);
        if (tt == 0) {
          c.drawRect(r, _fill..color = KJ.mix(floorBase, KJ.black, v * 0.35));
          c.drawRect(r.deflate(2), _fill..color = KJ.mix(floorBase, tc, 0.06).withOpacity(0.35));
          if (v > 0.93) {
            c.drawRect(Rect.fromLTWH(x * ts + 6, y * ts + 18, 28, 3), _fill..color = KJ.gold.withOpacity(0.12));
          }
          if (y > 0 && lv.t[(y - 1) * lv.w + x] != 0) {
            c.drawRect(Rect.fromLTWH(x * ts, y * ts, ts, 12), _fill..color = KJ.black.withOpacity(0.35));
          }
          if (x > 0 && lv.t[y * lv.w + x - 1] != 0) {
            c.drawRect(Rect.fromLTWH(x * ts, y * ts, 8, ts), _fill..color = KJ.black.withOpacity(0.22));
          }
        } else if (tt == 1) {
          final bool below = y + 1 < lv.h && lv.t[(y + 1) * lv.w + x] == 0;
          if (below) {
            c.drawRect(Rect.fromLTWH(x * ts, y * ts + ts - 2, ts + 0.6, 12), _fill..color = KJ.dark(wallBase, 0.6));
            c.drawRect(Rect.fromLTWH(x * ts, y * ts + ts + 6, ts + 0.6, 6), _fill..color = KJ.black.withOpacity(0.35));
          }
          _fill.color = KJ.mix(wallTop, KJ.black, v * 0.3);
          c.drawRect(r, _fill);
          c.drawRect(r.deflate(3), _fill..color = KJ.mix(wallTop, KJ.gold, 0.12).withOpacity(0.6));
          c.drawLine(Offset(x * ts, y * ts + 0.5), Offset(x * ts + ts, y * ts + 0.5), _line..color = KJ.gold.withOpacity(0.25)..strokeWidth = 1);
        } else {
          c.drawRect(r, _fill..color = floorBase);
          final Rect b = Rect.fromLTWH(x * ts + 4, y * ts + 4, ts - 8, ts - 8);
          c.drawRect(b.shift(const Offset(3, 5)), _fill..color = KJ.black.withOpacity(0.4));
          c.drawRect(b, _fill..color = KJ.mix(KJ.black, KJ.gold, 0.38));
          c.drawRect(b.deflate(3), _fill..color = KJ.mix(KJ.black, KJ.gold, 0.5));
          _line
            ..color = KJ.gold.withOpacity(0.8)
            ..strokeWidth = 1.5;
          c.drawRect(b, _line);
          c.drawLine(b.topLeft, b.bottomRight, _line);
          c.drawLine(b.topRight, b.bottomLeft, _line);
        }
      }
    }
  }

  void _decals(Canvas c, Rect view) {
    for (final Decal d in sim.decals) {
      if (d.x < view.left || d.x > view.right || d.y < view.top || d.y > view.bottom) continue;
      c.drawCircle(Offset(d.x, d.y), d.r, _fill..color = d.color.withOpacity(0.7));
    }
  }

  void _exitAndCores(Canvas c, Rect view) {
    if (sim.cfg.mode == 0) {
      final Offset e = lv.exit;
      final bool open = sim.exitOpen;
      final double pulse = 0.5 + 0.5 * math.sin(sim.exitPulse * 3);
      c.drawCircle(e, 48 + pulse * 5, _blur..color = (open ? KJ.gold : KJ.maroon).withOpacity(0.5));
      _line
        ..color = open ? KJ.gold : KJ.maroon
        ..strokeWidth = 4;
      c.drawCircle(e, 40, _line);
      c.drawCircle(e, 28, _line..strokeWidth = 2);
      // gate arrows
      final Path p = Path()
        ..moveTo(e.dx - 10, e.dy - 10)
        ..lineTo(e.dx + 12, e.dy)
        ..lineTo(e.dx - 10, e.dy + 10)
        ..close();
      c.drawPath(p, _fill..color = (open ? KJ.lime : KJ.dark(KJ.maroon, 0.2)));
    }
    for (final CoreE core in sim.cores) {
      final Offset o = Offset(core.x, core.y);
      if (!core.alive) {
        c.drawCircle(o, 20, _fill..color = KJ.dark(KJ.maroon, 0.7));
        continue;
      }
      c.drawCircle(o, 34, _blur..color = KJ.maroon.withOpacity(0.55 + 0.25 * math.sin(clock * 5)));
      c.drawCircle(o, 22, _fill..color = KJ.mix(KJ.black, KJ.maroon, 0.7));
      c.drawCircle(o, 12 + 2 * math.sin(clock * 6), _fill..color = KJ.gold);
      _line
        ..color = KJ.gold
        ..strokeWidth = 3;
      c.drawCircle(o, 24, _line);
      c.drawRect(Rect.fromLTWH(o.dx - 22, o.dy - 36, 44, 5), _fill..color = KJ.black);
      c.drawRect(Rect.fromLTWH(o.dx - 22, o.dy - 36, 44 * core.hp / core.maxHp, 5), _fill..color = KJ.lime);
    }
  }

  void _pickups(Canvas c, Rect view) {
    for (final Pickup k in sim.pickups) {
      if (!view.contains(Offset(k.x, k.y))) continue;
      final Offset o = Offset(k.x, k.y + math.sin(clock * 3 + k.x) * 2);
      Color col;
      switch (k.type) {
        case 0:
          col = KJ.gold;
          break;
        case 1:
          col = KJ.lime;
          break;
        case 2:
          col = KJ.gold;
          break;
        case 3:
          col = KJ.maroon;
          break;
        default:
          col = KJ.lime;
      }
      c.drawCircle(o, 14, _blur..color = col.withOpacity(0.5));
      switch (k.type) {
        case 0:
          for (int i = -1; i <= 1; i++) {
            c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o.translate(i * 5.0, 0), width: 4, height: 12), const Radius.circular(2)), _fill..color = KJ.gold);
          }
          break;
        case 1:
          c.drawRect(Rect.fromCenter(center: o, width: 16, height: 16), _fill..color = KJ.black);
          c.drawRect(Rect.fromCenter(center: o, width: 4, height: 12), _fill..color = KJ.lime);
          c.drawRect(Rect.fromCenter(center: o, width: 12, height: 4), _fill..color = KJ.lime);
          break;
        case 2:
          c.drawCircle(o, 8, _fill..color = KJ.gold);
          c.drawCircle(o, 5, _fill..color = KJ.dark(KJ.gold, 0.35));
          break;
        case 3:
          c.drawCircle(o, 8, _fill..color = KJ.maroon);
          c.drawRect(Rect.fromCenter(center: o.translate(0, -8), width: 4, height: 5), _fill..color = KJ.gold);
          break;
        default:
          final Path p = Path()
            ..moveTo(o.dx, o.dy - 9)
            ..lineTo(o.dx + 7, o.dy)
            ..lineTo(o.dx, o.dy + 9)
            ..lineTo(o.dx - 7, o.dy)
            ..close();
          c.drawPath(p, _fill..color = KJ.lime);
      }
    }
  }

  // ---------------------------------------------------------------- traps
  void _trap(Canvas c, TrapE t) {
    final TrapDef d = kTraps[t.def];
    final Color col = <Color>[KJ.lime, KJ.gold, KJ.maroon][d.tint];
    final Offset o = Offset(t.x, t.y);
    final bool dis = t.disabled > 0;
    final double ph = d.period > 0 ? t.timer % d.period : 0;
    if (dis) {
      c.drawCircle(o, 10, _fill..color = KJ.dark(col, 0.7));
      return;
    }
    switch (d.arch) {
      case 0:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 56, height: 56), const Radius.circular(6)), _fill..color = KJ.mix(KJ.black, col, 0.18));
        for (int i = -1; i <= 1; i++) {
          for (int j = -1; j <= 1; j++) {
            final Offset q = o.translate(i * 15.0, j * 15.0);
            if (t.active) {
              final Path p = Path()
                ..moveTo(q.dx, q.dy - 9)
                ..lineTo(q.dx + 5, q.dy + 5)
                ..lineTo(q.dx - 5, q.dy + 5)
                ..close();
              c.drawPath(p, _fill..color = col);
            } else {
              c.drawCircle(q, 2.5, _fill..color = KJ.dark(col, 0.4));
            }
          }
        }
        break;
      case 1:
        final double hx = math.cos(t.ang) * t.len / 2, hy = math.sin(t.ang) * t.len / 2;
        final Offset a = o.translate(-hx, -hy), b = o.translate(hx, hy);
        c.drawCircle(a, 6, _fill..color = KJ.dark(col, 0.2));
        c.drawCircle(b, 6, _fill..color = KJ.dark(col, 0.2));
        if (t.active) {
          c.drawLine(a, b, _blur..style = PaintingStyle.stroke..strokeWidth = 8..color = col.withOpacity(0.5));
          _blur.style = PaintingStyle.fill;
          c.drawLine(a, b, _line..color = col..strokeWidth = 2.5);
        }
        break;
      case 2:
        c.drawCircle(o, 12, _fill..color = KJ.mix(KJ.black, KJ.maroon, 0.5));
        c.drawCircle(o, 5, _fill..color = (math.sin(clock * 6 + t.x) > 0 ? KJ.gold : KJ.maroon));
        _line
          ..color = KJ.gold.withOpacity(0.6)
          ..strokeWidth = 1.5;
        c.drawCircle(o, 12, _line);
        break;
      case 3:
        c.drawCircle(o, 11, _fill..color = KJ.mix(KJ.black, col, 0.3));
        c.drawCircle(o, 5, _fill..color = KJ.black);
        if (t.active) {
          final Path p = Path()..moveTo(o.dx, o.dy);
          final double fl = d.radius * (0.9 + 0.1 * math.sin(clock * 30));
          final double a = t.ang;
          p.lineTo(o.dx + math.cos(a - 0.22) * fl, o.dy + math.sin(a - 0.22) * fl);
          p.lineTo(o.dx + math.cos(a + 0.22) * fl, o.dy + math.sin(a + 0.22) * fl);
          p.close();
          c.drawPath(p, _blur..color = KJ.gold.withOpacity(0.7));
          final Path q = Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx + math.cos(a - 0.12) * fl * 0.8, o.dy + math.sin(a - 0.12) * fl * 0.8)
            ..lineTo(o.dx + math.cos(a + 0.12) * fl * 0.8, o.dy + math.sin(a + 0.12) * fl * 0.8)
            ..close();
          c.drawPath(q, _fill..color = KJ.maroon.withOpacity(0.8));
        } else if (d.period > 0 && ph > d.period - 0.6) {
          c.drawCircle(o, 14, _line..color = KJ.gold..strokeWidth = 2);
        }
        break;
      case 4:
        c.drawRect(Rect.fromCenter(center: o, width: d.radius * 1.5, height: d.radius * 1.5), _fill..color = KJ.mix(KJ.black, col, 0.25));
        _line
          ..color = col.withOpacity(0.8)
          ..strokeWidth = 2;
        c.drawRect(Rect.fromCenter(center: o, width: d.radius * 1.5, height: d.radius * 1.5), _line);
        if (t.active) {
          final math.Random r = math.Random((clock * 20).floor() + t.x.toInt());
          for (int i = 0; i < 4; i++) {
            final Path p = Path()..moveTo(o.dx + (r.nextDouble() - 0.5) * 60, o.dy + (r.nextDouble() - 0.5) * 60);
            for (int k = 0; k < 4; k++) {
              p.lineTo(o.dx + (r.nextDouble() - 0.5) * 70, o.dy + (r.nextDouble() - 0.5) * 70);
            }
            c.drawPath(p, _line..color = col..strokeWidth = 2);
          }
        }
        break;
      case 5:
        c.drawCircle(o, d.radius, _fill..color = col.withOpacity(0.10));
        for (int i = 0; i < 5; i++) {
          final double a = clock * 0.6 + i * 1.3;
          c.drawCircle(o.translate(math.cos(a) * d.radius * 0.5, math.sin(a * 1.1) * d.radius * 0.5), 22 + 6 * math.sin(clock + i), _fill..color = col.withOpacity(0.14));
        }
        c.drawCircle(o, 7, _fill..color = KJ.dark(col, 0.4));
        break;
      case 6:
        final Offset sp = trapDynPos(t);
        if (d.id == 12) {
          final Offset a = o.translate(-math.cos(t.ang) * 150, -math.sin(t.ang) * 150), b = o.translate(math.cos(t.ang) * 150, math.sin(t.ang) * 150);
          c.drawLine(a, b, _line..color = KJ.dark(col, 0.4)..strokeWidth = 5);
        } else {
          c.drawCircle(o, 110, _line..color = KJ.dark(col, 0.5)..strokeWidth = 2);
        }
        c.save();
        c.translate(sp.dx, sp.dy);
        c.rotate(clock * 14);
        final Path p = Path();
        for (int i = 0; i < 16; i++) {
          final double rr = i.isEven ? 28 : 19;
          final double a = i * math.pi / 8;
          if (i == 0) {
            p.moveTo(math.cos(a) * rr, math.sin(a) * rr);
          } else {
            p.lineTo(math.cos(a) * rr, math.sin(a) * rr);
          }
        }
        p.close();
        c.drawPath(p, _fill..color = KJ.mix(KJ.black, KJ.gold, 0.55));
        c.drawPath(p, _line..color = col..strokeWidth = 2);
        c.drawCircle(Offset.zero, 5, _fill..color = KJ.black);
        c.restore();
        break;
      case 7:
        c.drawCircle(o, 17, _fill..color = KJ.mix(KJ.black, col, 0.3));
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(t.aim);
        c.drawRect(Rect.fromLTWH(0, -4, d.id == 14 ? 26 : 34, 8), _fill..color = KJ.mix(KJ.black, KJ.gold, 0.2));
        c.restore();
        c.drawCircle(o, 6, _fill..color = KJ.maroon);
        break;
      case 8:
        final bool warn = ph > d.period - 1.0;
        c.drawRect(Rect.fromCenter(center: o, width: d.radius * 2, height: d.radius * 2), _fill..color = KJ.mix(KJ.black, col, t.active ? 0.6 : 0.15));
        if (warn && !t.active && (clock * 8).floor().isEven) {
          c.drawRect(Rect.fromCenter(center: o, width: d.radius * 2, height: d.radius * 2), _line..color = KJ.maroon..strokeWidth = 3);
        }
        _line
          ..color = KJ.gold.withOpacity(0.7)
          ..strokeWidth = 2;
        for (int i = -2; i <= 2; i++) {
          c.drawLine(o.translate(i * 16.0 - 14, -d.radius), o.translate(i * 16.0 + 14, d.radius), _line);
        }
        break;
      case 9:
        c.drawCircle(o, d.radius, _fill..color = KJ.mix(KJ.black, KJ.maroon, 0.3).withOpacity(0.85));
        c.drawCircle(o.translate(-d.radius * 0.3, -d.radius * 0.3), d.radius * 0.25, _fill..color = col.withOpacity(0.25));
        break;
      case 10:
        for (int i = 0; i < 3; i++) {
          final double rr = d.radius * ((clock * 0.5 + i / 3) % 1.0);
          _line
            ..color = col.withOpacity(1 - rr / d.radius)
            ..strokeWidth = 2;
          c.drawCircle(o, d.id == 21 ? d.radius - rr : rr, _line);
        }
        c.drawCircle(o, 12, _fill..color = KJ.mix(KJ.black, col, 0.5));
        break;
      case 11:
        c.drawCircle(o, d.radius, _fill..color = KJ.mix(KJ.black, col, t.active ? 0.6 : 0.2));
        _line
          ..color = col
          ..strokeWidth = 2;
        c.drawCircle(o, d.radius, _line);
        break;
      case 12:
        final bool closed = t.active;
        _fill.color = KJ.mix(KJ.black, col, 0.5);
        final double gap = closed ? 2 : 10;
        c.drawArc(Rect.fromCircle(center: o, radius: 16), math.pi, math.pi, true, _fill);
        c.drawArc(Rect.fromCircle(center: o.translate(0, gap), radius: 16), 0, math.pi, true, _fill);
        break;
      case 13:
        c.drawCircle(o, 12, _fill..color = KJ.mix(KJ.black, col, 0.5));
        if (t.active) {
          final double f = (ph / 0.5).clamp(0.0, 1.0);
          _line
            ..color = col.withOpacity(1 - f)
            ..strokeWidth = 4;
          c.drawCircle(o, d.radius * f, _line);
        }
        break;
      case 14:
        c.drawRect(Rect.fromCenter(center: o, width: 90, height: 50), _fill..color = KJ.mix(KJ.black, col, 0.15));
        final double a = d.id == 29 ? t.timer * 0.8 : t.ang;
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(a);
        for (int i = -2; i <= 2; i++) {
          final double xx = ((i * 20 + clock * 60) % 100) - 50;
          final Path p = Path()
            ..moveTo(xx, -10)
            ..lineTo(xx + 10, 0)
            ..lineTo(xx, 10);
          c.drawPath(p, _line..color = col..strokeWidth = 3);
        }
        c.restore();
        break;
    }
  }

  void _deploys(Canvas c) {
    for (final Deployable d in sim.deploys) {
      final Offset o = Offset(d.x, d.y);
      switch (d.kind) {
        case 0:
          paintRobot(c, const RobotLook(Color(0x8032CD32), Color(0x80FFD700), Color(0xCC32CD32), 0, 1, 26), d.x, d.y, clock * 2, alpha: 0.6);
          break;
        case 1:
          c.drawCircle(o, 13, _fill..color = KJ.mix(KJ.black, KJ.lime, 0.5));
          c.save();
          c.translate(o.dx, o.dy);
          c.rotate(d.ang);
          c.drawRect(const Rect.fromLTWH(0, -3, 22, 6), _fill..color = KJ.gold);
          c.restore();
          break;
        case 2:
          c.drawCircle(o, 9, _fill..color = KJ.mix(KJ.black, KJ.lime, 0.5));
          c.drawCircle(o, 3, _fill..color = math.sin(clock * 8) > 0 ? KJ.lime : KJ.black);
          break;
        case 3:
          c.save();
          c.translate(o.dx, o.dy);
          c.rotate(d.ang);
          c.drawLine(const Offset(0, -70), const Offset(0, 70), _line..color = KJ.lime..strokeWidth = 2.5);
          c.drawCircle(const Offset(0, -70), 4, _fill..color = KJ.gold);
          c.drawCircle(const Offset(0, 70), 4, _fill..color = KJ.gold);
          c.restore();
          break;
        case 4:
          for (int i = 0; i < 7; i++) {
            final double a = clock * 0.4 + i * 0.9;
            c.drawCircle(o.translate(math.cos(a) * d.r * 0.45, math.sin(a * 1.2) * d.r * 0.45), d.r * 0.5,
                _fill..color = KJ.mix(KJ.black, KJ.lime, 0.22).withOpacity(0.5));
          }
          break;
        case 5:
          c.drawCircle(o, d.r, _fill..color = KJ.maroon.withOpacity(0.25));
          break;
        case 6:
          for (int i = 0; i < 2; i++) {
            final double f = (clock * 1.5 + i * 0.5) % 1.0;
            c.drawCircle(o, 14 + f * 50, _line..color = KJ.gold.withOpacity(1 - f)..strokeWidth = 2);
          }
          c.drawCircle(o, 8, _fill..color = KJ.gold);
          break;
        case 7:
          c.drawCircle(o, 8, _fill..color = KJ.maroon);
          c.drawCircle(o, 3, _fill..color = math.sin(clock * 20) > 0 ? KJ.gold : KJ.black);
          break;
      }
    }
  }

  void _cones(Canvas c) {
    for (final EnemyE e in sim.enemies) {
      if (!e.seen || e.state == 2 || e.stun > 0) continue;
      final EnemyDef d = kEnemies[e.type];
      final double len = d.vision * 0.85;
      final Path p = Path()..moveTo(e.x, e.y);
      const int n = 14;
      for (int i = 0; i <= n; i++) {
        final double a = e.ang - d.fov / 2 + d.fov * i / n;
        final double l = lv.castRay(e.x, e.y, a, len);
        p.lineTo(e.x + math.cos(a) * l, e.y + math.sin(a) * l);
      }
      p.close();
      c.drawPath(p, _fill..color = (e.state == 1 ? KJ.gold : KJ.mix(KJ.gold, KJ.maroon, 0.3)).withOpacity(e.state == 1 ? 0.17 : 0.11));
    }
  }

  void _enemy(Canvas c, EnemyE e) {
    final EnemyDef d = kEnemies[e.type];
    final RobotLook look = _enemyLook(e);
    paintRobot(c, look, e.x, e.y, e.ang, walk: clock * 6 + e.id, alpha: 1);
    if (e.stun > 0) {
      for (int i = 0; i < 3; i++) {
        final double a = clock * 8 + i * 2.1;
        c.drawCircle(Offset(e.x + math.cos(a) * 14, e.y - 20 + math.sin(a) * 5), 2.5, _fill..color = KJ.gold);
      }
    }
    if (e.burn > 0) {
      c.drawCircle(Offset(e.x, e.y), 16, _blur..color = KJ.maroon.withOpacity(0.5));
    }
    if (d.boss || e.hp < e.maxHp * 0.999) {
      final double f = e.maxHp <= 1 ? e.hp : e.hp / e.maxHp;
      final double w = d.boss ? 50 : 28;
      c.drawRect(Rect.fromLTWH(e.x - w / 2, e.y - 28 * d.size, w, 4), _fill..color = KJ.black.withOpacity(0.8));
      c.drawRect(Rect.fromLTWH(e.x - w / 2, e.y - 28 * d.size, w * f.clamp(0.0, 1.0), 4), _fill..color = d.boss ? KJ.gold : KJ.maroon);
    }
    if (e.state == 2) {
      c.drawRect(Rect.fromLTWH(e.x - 2, e.y - 44 * d.size, 4, 10), _fill..color = KJ.gold);
      c.drawCircle(Offset(e.x, e.y - 29 * d.size), 2.5, _fill..color = KJ.gold);
    } else if (e.detect > 0.04) {
      _line
        ..color = KJ.mix(KJ.gold, KJ.maroon, e.detect)
        ..strokeWidth = 3;
      c.drawArc(Rect.fromCircle(center: Offset(e.x, e.y - 36 * d.size), radius: 7), -math.pi / 2, 2 * math.pi * e.detect.clamp(0.0, 1.0), false, _line);
    }
    if (sim.radarT > 0 && !e.seen) {
      c.drawCircle(Offset(e.x, e.y), 20 + 3 * math.sin(clock * 5), _line..color = KJ.maroon..strokeWidth = 2);
    }
  }

  void _player(Canvas c, PlayerE p) {
    final bool me = p.id == localId;
    final bool cloaked = p.cloak > 0;
    if (p.down) {
      final BodyPose bp = deathPose(kStyles[0], 1, 0.3, p.ang, p.ang);
      paintRobot(c, _playerLook(p).asDead(), p.x, p.y, p.ang, pose: bp);
      _line
        ..color = KJ.lime
        ..strokeWidth = 3;
      c.drawArc(Rect.fromCircle(center: Offset(p.x, p.y), radius: 24), -math.pi / 2, 2 * math.pi * p.reviveProg, false, _line);
      _label(c, 'REVIVE', p.x, p.y - 34, 10, KJ.lime);
      return;
    }
    // aura / trail by workshop cosmetics
    final int aura = p.aura;
    if (aura > 0) {
      final Color ac = <Color>[KJ.lime, KJ.gold, KJ.maroon][aura % 3];
      c.drawCircle(Offset(p.x, p.y), 22 + (aura / 600) * 16, _blur..color = ac.withOpacity(0.18 + aura / 3000));
    }
    final double a = cloaked ? 0.35 : 1.0;
    final bool moving = (p.input.mx.abs() + p.input.my.abs()) > 0.1 || p.dashT > 0;
    paintRobot(c, _playerLook(p), p.x, p.y, p.ang,
        walk: p.walk, recoil: p.recoil.clamp(0.0, 1.0), alpha: a, meleeSwing: p.meleeAnim > 0 ? 1 : 0);
    if (p.meleeAnim > 0) {
      final double f = 1 - p.meleeAnim / 0.22;
      _line
        ..color = KJ.gold.withOpacity(1 - f)
        ..strokeWidth = 5;
      c.drawArc(Rect.fromCircle(center: Offset(p.x, p.y), radius: 40), p.ang - 1.2 + f * 1.4, 1.0, false, _line);
    }
    if (p.barrier > 0) {
      c.drawCircle(Offset(p.x, p.y), 26, _blur..color = KJ.lime.withOpacity(0.5));
      c.drawCircle(Offset(p.x, p.y), 24, _line..color = KJ.lime..strokeWidth = 2);
    }
    if (p.phase > 0) {
      c.drawCircle(Offset(p.x, p.y), 24, _line..color = KJ.gold.withOpacity(0.6)..strokeWidth = 2);
    }
    if (p.flashT > 0) {
      c.drawCircle(Offset(p.x, p.y), 18, _fill..color = KJ.maroon.withOpacity(0.5));
    }
    if (p.crouch) {
      c.drawCircle(Offset(p.x, p.y), 3, _fill..color = KJ.lime);
    }
    if (p.trail > 0 && moving) {
      final Color tc = <Color>[KJ.lime, KJ.gold, KJ.maroon][p.trail % 3];
      c.drawCircle(Offset(p.x - math.cos(p.ang) * 18, p.y - math.sin(p.ang) * 18), 3 + (p.trail / 600) * 4, _blur..color = tc.withOpacity(0.6));
    }
    if (!me || sim.players.length > 1) {
      _label(c, p.name, p.x, p.y - 30, 11, me ? KJ.lime : KJ.gold);
    }
    // hp bar for allies
    if (!me) {
      c.drawRect(Rect.fromLTWH(p.x - 16, p.y - 24, 32, 3), _fill..color = KJ.black);
      c.drawRect(Rect.fromLTWH(p.x - 16, p.y - 24, 32 * (p.hp / p.maxHp).clamp(0.0, 1.0), 3), _fill..color = KJ.lime);
    }
  }

  void _label(Canvas c, String s, double x, double y, double size, Color col) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: s, style: KJ.t(size, color: col, ls: 0.5)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(x - tp.width / 2, y - tp.height / 2));
  }

  // ---------------------------------------------------------------- kill FX (killer side)
  void _killerFx(Canvas c, DeathAnimE d) {
    final int fx = d.anim.killerFx;
    final int cat = fx ~/ 10; // 0 stealth, 1 stealth brutal, 2 open, 3 open brutal
    final int v = fx % 10;
    final double t = d.t;
    if (t > 0.7) return;
    final double f = (t / 0.7).clamp(0.0, 1.0);
    final Offset o = Offset(d.x, d.y);
    final double toKiller = math.atan2(d.ky - d.y, d.kx - d.x);
    final Color c1 = v.isEven ? KJ.gold : KJ.lime;
    final Color c2 = v.isEven ? KJ.lime : KJ.gold;
    if (cat == 0 || cat == 1) {
      final int slashes = (cat == 0 ? 1 : 2) + v % 3;
      for (int i = 0; i < slashes; i++) {
        final double start = toKiller + math.pi + (i - slashes / 2) * 0.7 + v * 0.35;
        _line
          ..color = (i.isEven ? c1 : c2).withOpacity(1 - f)
          ..strokeWidth = 5 * (1 - f) + 1;
        c.drawArc(Rect.fromCircle(center: o, radius: 22 + v * 2.0 + i * 5), start, 1.8 * math.min(1.0, f * 2.5), false, _line);
      }
      if (cat == 1) {
        c.drawCircle(o, 10 + f * 44, _line..color = KJ.maroon.withOpacity(1 - f)..strokeWidth = 4);
      }
    } else {
      final Offset k = Offset(d.kx, d.ky);
      c.drawLine(k, o, _line..color = c1.withOpacity(1 - f)..strokeWidth = 2.5 * (1 - f) + 0.5);
      c.drawCircle(o, 8 + f * (cat == 3 ? 55 : 28), _line..color = (cat == 3 ? KJ.maroon : c2).withOpacity(1 - f)..strokeWidth = 3);
      if (cat == 3) {
        for (int i = 0; i < 4 + v % 3; i++) {
          final double a = i * (2 * math.pi / (4 + v % 3)) + v;
          c.drawLine(o.translate(math.cos(a) * 10, math.sin(a) * 10), o.translate(math.cos(a) * (20 + f * 50), math.sin(a) * (20 + f * 50)),
              _line..color = KJ.gold.withOpacity(1 - f)..strokeWidth = 2);
        }
      }
    }
  }

  // ---------------------------------------------------------------- lighting
  void _lighting(Canvas c, Rect view) {
    c.saveLayer(view, Paint());
    c.drawRect(view, _fill..color = KJ.black.withOpacity(0.9));
    for (final PlayerE p in sim.players) {
      if (p.down) continue;
      final double r = (p.id == localId ? 520 : 380) * p.viewMul2();
      _fill
        ..shader = ui.Gradient.radial(Offset(p.x, p.y), r, [KJ.black, KJ.black.withOpacity(0.85), KJ.black.withOpacity(0.0)], [0.0, 0.55, 1.0])
        ..blendMode = BlendMode.dstOut;
      c.drawCircle(Offset(p.x, p.y), r, _fill);
      _fill
        ..shader = null
        ..blendMode = BlendMode.srcOver;
    }
    // exit and core beacons are lit
    final List<Offset> beacons = [];
    if (sim.cfg.mode == 0 && sim.exitOpen) beacons.add(lv.exit);
    for (final CoreE k in sim.cores) {
      if (k.alive) beacons.add(Offset(k.x, k.y));
    }
    for (final Offset b in beacons) {
      _fill
        ..shader = ui.Gradient.radial(b, 110, [KJ.black.withOpacity(0.8), KJ.black.withOpacity(0.0)])
        ..blendMode = BlendMode.dstOut;
      c.drawCircle(b, 110, _fill);
      _fill
        ..shader = null
        ..blendMode = BlendMode.srcOver;
    }
    c.restore();
  }

  void _bulletsAndParticles(Canvas c, Rect view) {
    for (final Bullet b in sim.bullets) {
      if (!view.contains(Offset(b.x, b.y))) continue;
      final bool friendly = b.owner >= 0;
      final Color col = friendly ? KJ.lime : KJ.mix(KJ.maroon, KJ.gold, 0.4);
      final double len = math.sqrt(b.vx * b.vx + b.vy * b.vy);
      final double tail = b.kind == 2 ? 0.06 : 0.022;
      final Offset tp = Offset(b.x - b.vx * tail, b.y - b.vy * tail);
      switch (b.kind) {
        case 1:
          c.drawCircle(Offset(b.x, b.y), 6, _fill..color = KJ.gold);
          c.drawCircle(tp, 5, _blur..color = KJ.maroon.withOpacity(0.7));
          break;
        case 3:
          c.drawCircle(Offset(b.x, b.y), 8, _blur..color = (b.x.toInt() % 2 == 0 ? KJ.gold : KJ.maroon).withOpacity(0.7));
          break;
        default:
          if (len > 1) {
            c.drawLine(tp, Offset(b.x, b.y), _line..color = col..strokeWidth = b.kind == 2 ? 4 : 2.5..strokeCap = StrokeCap.round);
            c.drawLine(tp, Offset(b.x, b.y), _blur..style = PaintingStyle.stroke..strokeWidth = 6..color = col.withOpacity(0.4));
            _blur.style = PaintingStyle.fill;
          }
      }
    }
    for (final Particle p in sim.particles) {
      if (p.x < view.left || p.x > view.right || p.y < view.top || p.y > view.bottom) continue;
      final double f = (p.life / p.max).clamp(0.0, 1.0);
      switch (p.type) {
        case 4:
          _line
            ..color = p.color.withOpacity(f)
            ..strokeWidth = 5 * f + 1;
          c.drawCircle(Offset(p.x, p.y), p.size * (1 - f), _line);
          break;
        case 1:
          c.drawCircle(Offset(p.x, p.y), p.size * (1.5 - f), _fill..color = p.color.withOpacity(f * 0.55));
          break;
        case 2:
          c.drawCircle(Offset(p.x, p.y), p.size * f + 1, _fill..color = p.color.withOpacity(f));
          break;
        default:
          c.drawCircle(Offset(p.x, p.y), p.size * (0.5 + f * 0.5), _fill..color = p.color.withOpacity(f));
      }
    }
  }

  @override
  bool shouldRepaint(covariant GamePainter old) => true;
}

extension _ViewMul on PlayerE {
  double viewMul2() => (lo.bonus['view'] ?? 0) + 1;
}

extension _Living on RobotLook {
  /// Keeps the visor glowing at the start of a death animation.
  RobotLook asLiving(double t) => t < 0.15 ? RobotLook(body, accent, KJ.gold, hat, scale, wlen) : this;
}

class MiniMapPainter extends CustomPainter {
  final GameSim sim;
  final int localId;
  final Listenable repaint;
  MiniMapPainter(this.sim, this.localId, this.repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final Level lv = sim.lv;
    final double s = size.width / lv.w;
    canvas.drawRect(Offset.zero & size, Paint()..color = KJ.black.withOpacity(0.78));
    final Paint p = Paint();
    for (int cy = 0; cy < sim.exH; cy++) {
      for (int cx = 0; cx < sim.exW; cx++) {
        if (sim.explored[cy * sim.exW + cx] == 0) continue;
        for (int y = cy * 4; y < math.min(lv.h, cy * 4 + 4); y++) {
          for (int x = cx * 4; x < math.min(lv.w, cx * 4 + 4); x++) {
            final int t = lv.t[y * lv.w + x];
            if (t == 0) continue;
            p.color = t == 1 ? KJ.mix(KJ.black, KJ.gold, 0.45) : KJ.dark(KJ.gold, 0.2);
            canvas.drawRect(Rect.fromLTWH(x * s, y * s, s + 0.5, s + 0.5), p);
          }
        }
      }
    }
    if (sim.cfg.mode == 0) {
      canvas.drawCircle(Offset(lv.exit.dx / Level.ts * s, lv.exit.dy / Level.ts * s), 4, p..color = sim.exitOpen ? KJ.gold : KJ.maroon);
    }
    for (final CoreE c in sim.cores) {
      if (c.alive) canvas.drawCircle(Offset(c.x / Level.ts * s, c.y / Level.ts * s), 3, p..color = KJ.maroon);
    }
    if (sim.radarT > 0) {
      for (final EnemyE e in sim.enemies) {
        canvas.drawCircle(Offset(e.x / Level.ts * s, e.y / Level.ts * s), 2, p..color = KJ.maroon);
      }
    }
    for (final PlayerE pl in sim.players) {
      canvas.drawCircle(Offset(pl.x / Level.ts * s, pl.y / Level.ts * s), 3, p..color = pl.id == localId ? KJ.lime : KJ.gold);
    }
    canvas.drawRect(Offset.zero & size, Paint()..style = PaintingStyle.stroke..color = KJ.gold..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant MiniMapPainter old) => true;
}
