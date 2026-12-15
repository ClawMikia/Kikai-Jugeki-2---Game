import 'dart:math' as math;
import 'dart:ui';
import '../core/palette.dart';
import '../data/anims.dart';

class RobotLook {
  final Color body, accent, visor;
  final int hat;
  final double scale;
  final double wlen;
  final bool dead;
  const RobotLook(this.body, this.accent, this.visor, this.hat, this.scale, this.wlen, {this.dead = false});

  RobotLook asDead() => RobotLook(KJ.dark(body, 0.35), KJ.dark(accent, 0.4), KJ.dark(KJ.maroon, 0.6), hat, scale, wlen, dead: true);
}

class PartPose {
  double dx = 0, dy = 0, rot = 0, alpha = 1;
}

class BodyPose {
  double wx = 0, wy = 0, rot = 0, flat = 0;
  final List<PartPose> parts = List<PartPose>.generate(7, (_) => PartPose());
}

double _rand(double seed, int i) {
  final double v = math.sin(seed * 12.9898 + i * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

/// Computes how a robot falls apart for a given style at time t (0..1).
BodyPose deathPose(DeathStyle s, double t, double seed, double away, double ang) {
  final BodyPose bp = BodyPose();
  final double te = 1 - math.pow(1 - t.clamp(0.0, 1.0), 3).toDouble();
  bp.wx = math.cos(away) * s.slide * te;
  bp.wy = math.sin(away) * s.slide * te;
  final double dir = seed > 0.5 ? 1 : -1;
  bp.rot = s.spin * 2 * math.pi * te * dir;
  bp.flat = s.flat * te;
  final double lr = -(ang + bp.rot);
  final double cl = math.cos(lr), sl = math.sin(lr);
  // part ids: 0 head, 1 torso, 2 armL, 3 armR, 4 legL, 5 legR, 6 weapon
  const List<int> bits = [1, 2, 4, 8, 16, 32, 0];
  for (int i = 0; i < 7; i++) {
    final PartPose pp = bp.parts[i];
    final bool detach = i == 6 ? true : ((s.mask & bits[i]) != 0 || s.explode);
    if (!detach) continue;
    final double a = s.explode ? _rand(seed, i) * 2 * math.pi : away + (_rand(seed, i + 10) - 0.5) * 2.4;
    final double sp = (i == 6 ? 40 : 90 + 170 * _rand(seed, i + 20)) * s.partSpeed;
    final double wx = math.cos(a) * sp * te * 0.6, wy = math.sin(a) * sp * te * 0.6;
    pp.dx = wx * cl - wy * sl;
    pp.dy = wx * sl + wy * cl;
    pp.rot = (_rand(seed, i + 30) - 0.5) * 12 * te;
  }
  return bp;
}

final Paint _p = Paint();
final Paint _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

void paintRobot(Canvas c, RobotLook L, double x, double y, double ang,
    {BodyPose? pose, double walk = 0, double recoil = 0, double alpha = 1, bool shadow = true, double meleeSwing = 0}) {
  c.save();
  c.translate(x, y);
  final double sc = L.scale;
  if (shadow) {
    _p
      ..color = KJ.black.withOpacity(0.38 * alpha)
      ..shader = null
      ..style = PaintingStyle.fill;
    c.drawOval(Rect.fromCenter(center: Offset(5 * sc, 7 * sc), width: 30 * sc, height: 34 * sc), _p);
  }
  if (pose != null) c.translate(pose.wx, pose.wy);
  c.rotate(ang + (pose?.rot ?? 0));
  final double flat = pose?.flat ?? 0;
  c.scale(sc * (1 - flat * 0.25), sc * (1 - flat * 0.55));
  final Color body = L.body, acc = L.accent;

  void withPose(int i, void Function() draw) {
    final PartPose? pp = pose?.parts[i];
    c.save();
    if (pp != null) {
      c.translate(pp.dx, pp.dy);
      c.rotate(pp.rot);
    }
    draw();
    c.restore();
  }

  final double sw = math.sin(walk) * 4;
  // legs
  withPose(4, () {
    _p
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = KJ.dark(body, 0.45).withOpacity(alpha);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(-3 + sw, -7), width: 12, height: 8), const Radius.circular(3)), _p);
  });
  withPose(5, () {
    _p
      ..shader = null
      ..color = KJ.dark(body, 0.45).withOpacity(alpha);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(-3 - sw, 7), width: 12, height: 8), const Radius.circular(3)), _p);
  });
  // arms (back)
  withPose(2, () {
    _p
      ..shader = null
      ..color = KJ.dark(body, 0.25).withOpacity(alpha);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(3, -15), width: 14, height: 7), const Radius.circular(3)), _p);
    _p.color = acc.withOpacity(alpha);
    c.drawCircle(const Offset(1, -15), 6, _p);
  });
  // torso
  withPose(1, () {
    final Rect r = Rect.fromCenter(center: Offset.zero, width: 22, height: 26);
    _p
      ..style = PaintingStyle.fill
      ..shader = Gradient.linear(const Offset(0, -13), const Offset(0, 13),
          [KJ.hi(body, 0.25).withOpacity(alpha), body.withOpacity(alpha), KJ.dark(body, 0.5).withOpacity(alpha)], [0, 0.5, 1]);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), _p);
    _p
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = acc.withOpacity(0.8 * alpha);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), _p);
    _p
      ..style = PaintingStyle.fill
      ..color = acc.withOpacity(0.9 * alpha);
    c.drawRect(Rect.fromCenter(center: const Offset(2, 0), width: 4, height: 10), _p);
    c.drawRect(Rect.fromCenter(center: const Offset(-8, 0), width: 3, height: 18), _p);
  });
  // weapon arm + weapon
  withPose(3, () {
    _p
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = KJ.dark(body, 0.2).withOpacity(alpha);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(8, 13), width: 20, height: 7), const Radius.circular(3)), _p);
    _p.color = acc.withOpacity(alpha);
    c.drawCircle(const Offset(1, 15), 6, _p);
  });
  withPose(6, () {
    final double len = L.wlen;
    final double cx = 12 + len / 2 - recoil * 3 + meleeSwing * 6;
    _p
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = KJ.mix(KJ.black, KJ.gold, 0.12).withOpacity(alpha);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, 12), width: len, height: 5), const Radius.circular(2)), _p);
    _p.color = acc.withOpacity(alpha);
    c.drawRect(Rect.fromCenter(center: Offset(cx + len / 2 - 2, 12), width: 4, height: 6), _p);
    _p.color = KJ.mix(KJ.black, KJ.lime, 0.2).withOpacity(alpha);
    c.drawRect(Rect.fromCenter(center: Offset(cx - len / 4, 12), width: len / 3, height: 7), _p);
  });
  // head
  withPose(0, () {
    _p
      ..style = PaintingStyle.fill
      ..shader = Gradient.radial(const Offset(1, -2), 9, [KJ.hi(body, 0.3).withOpacity(alpha), KJ.dark(body, 0.35).withOpacity(alpha)]);
    c.drawCircle(const Offset(3, 0), 8.5, _p);
    _p.shader = null;
    // hat
    switch (L.hat) {
      case 0:
        _p.color = KJ.dark(acc, 0.45).withOpacity(alpha);
        c.drawArc(Rect.fromCircle(center: const Offset(2, 0), radius: 9.5), -1.9, 3.8, true, _p);
        break;
      case 1:
        _p.color = KJ.dark(acc, 0.5).withOpacity(alpha);
        c.drawCircle(const Offset(2, 0), 7.5, _p);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(10, 0), width: 7, height: 12), const Radius.circular(2)), _p);
        break;
      case 2:
        _p.color = KJ.dark(body, 0.55).withOpacity(alpha);
        c.drawCircle(const Offset(2, 0), 8, _p);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(10, 0), width: 8, height: 15), const Radius.circular(2)), _p);
        _p.color = acc.withOpacity(alpha);
        c.drawCircle(const Offset(3, 0), 2.5, _p);
        break;
      case 3:
        _p.color = KJ.dark(body, 0.6).withOpacity(alpha);
        c.drawCircle(const Offset(1, 0), 10.5, _p);
        break;
      case 4:
        _p.color = KJ.dark(acc, 0.5).withOpacity(alpha);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(2, 0), width: 18, height: 20), const Radius.circular(5)), _p);
        break;
      case 5:
        _p.color = KJ.dark(body, 0.6).withOpacity(alpha);
        c.drawArc(Rect.fromCircle(center: const Offset(3, 0), radius: 10), -1.6, 3.2, true, _p);
        break;
      case 6:
        _p.color = acc.withOpacity(alpha);
        for (int i = -2; i <= 2; i++) {
          c.drawCircle(Offset(-3, i * 3.6), 2.2, _p);
        }
        break;
    }
    // visor
    if (!L.dead) {
      _glow.color = L.visor.withOpacity(0.7 * alpha);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(8, 0), width: 5, height: 11), const Radius.circular(2)), _glow);
    }
    _p.color = L.visor.withOpacity(alpha);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(8, 0), width: 4, height: 10), const Radius.circular(2)), _p);
  });
  c.restore();
}
