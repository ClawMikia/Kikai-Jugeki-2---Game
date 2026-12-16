import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../data/enemies.dart';
import '../data/maps.dart';
import '../data/quests.dart';
import '../game/level.dart';
import '../game/painter.dart';
import '../game/sim.dart';
import '../game/sim_types.dart';
import '../net/net.dart';
import '../ui/kj_ui.dart';

class GameScreen extends StatefulWidget {
  final GameConfig cfg;
  final Map<int, Loadout> loadouts;
  final Map<int, String> names;
  const GameScreen({super.key, required this.cfg, required this.loadouts, required this.names});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late final GameSim sim;
  late final Ticker _ticker;
  final ValueNotifier<int> frame = ValueNotifier<int>(0);
  late final int role;
  late final int localId;
  Duration _last = Duration.zero;
  double camX = 0, camY = 0, zoom = 1, clock = 0;
  Size _size = const Size(1280, 720);
  Offset mouse = Offset.zero;
  bool mouseFire = false;
  bool paused = false;
  bool ended = false;
  bool crouchToggle = false;
  Offset moveStick = Offset.zero, aimStick = Offset.zero;
  bool aimActive = false;
  double aimAngle = 0;
  final PInput pulses = PInput();
  double snapT = 0, flushT = 0, minuteT = 0;
  Map<String, dynamic>? result;
  bool disconnected = false;
  final FocusNode _focus = FocusNode();

  bool get touch => Platform.isAndroid || Platform.isIOS;

  @override
  void initState() {
    super.initState();
    role = NetCtx.host != null ? 1 : (NetCtx.client != null ? 2 : 0);
    localId = role == 2 ? NetCtx.myPid : 0;
    final GameConfig cfg = widget.cfg;
    final Level lv = cfg.mode == 0
        ? LevelGen.campaign(cfg.mapIndex, cfg.stage, cfg.stageCount, kDiffs[cfg.diff].count)
        : LevelGen.arena(cfg.seed);
    sim = GameSim(cfg, lv, role: role, localId: localId);
    final List<int> ids = widget.loadouts.keys.toList()..sort();
    for (final int id in ids) {
      sim.addPlayer(id, widget.names[id] ?? 'P$id', widget.loadouts[id]!);
    }
    sim.onStat = (String k, int n) => Quests.report(k, n);
    final PlayerE? me = sim.local;
    if (me != null) {
      camX = me.x;
      camY = me.y;
    }
    if (role == 1) {
      NetCtx.host!.onMsg = (int pid, Map m) {
        if (m['t'] == 'in') sim.playerById(pid)?.input.applyJson(m);
      };
      NetCtx.host!.onLeave = (int pid) {
        final PlayerE? p = sim.playerById(pid);
        if (p != null) {
          p.down = true;
          p.hp = 0;
        }
      };
    }
    if (role == 2) {
      NetCtx.client!.onMsg = (Map m) {
        if (m['t'] == 'st') sim.applySnapshot(m);
      };
      NetCtx.client!.onClosed = () {
        if (mounted && !ended) setState(() => disconnected = true);
      };
    }
    final String track = cfg.mode == 1
        ? 'endless'
        : (cfg.stage == cfg.stageCount ? 'boss' : 'play${cfg.mapIndex % 4}');
    Audio.I.music(track);
    sim.say(cfg.mode == 1 ? 'ENDLESS SURVIVAL - HOLD THE LINE' : '${Maps.all[cfg.mapIndex].name.toUpperCase()}  -  STAGE ${cfg.stage}');
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    Save.I.flush();
    super.dispose();
  }

  // ------------------------------------------------------------ loop
  void _tick(Duration elapsed) {
    double dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt <= 0) return;
    if (dt > 0.1) dt = 0.1;
    clock += dt;
    final PlayerE? me = sim.local;
    if (me != null) {
      _buildInput(me);
    }
    if (!(paused && role == 0)) {
      sim.update(dt);
    }
    if (role == 1) {
      snapT += dt;
      if (snapT >= 1 / 15) {
        snapT = 0;
        NetCtx.host!.broadcast(sim.snapshot());
      }
    }
    // camera
    if (me != null) {
      final double lead = 0.12;
      final double wx = me.x + (math.cos(me.ang) * 60) * lead * 3;
      final double wy = me.y + (math.sin(me.ang) * 60) * lead * 3;
      final double k = math.min(1.0, dt * 8);
      camX += (wx - camX) * k;
      camY += (wy - camY) * k;
    }
    final double base = (_size.shortestSide / 760).clamp(0.55, 1.3);
    zoom = base * sim.killZoom;
    // periodic housekeeping
    flushT += dt;
    if (flushT > 4) {
      flushT = 0;
      Save.I.flushIfDirty();
    }
    if (sim.state == 0 && !paused) {
      minuteT += dt;
      if (minuteT >= 60) {
        minuteT = 0;
        Quests.report('minutes', 1);
      }
    }
    if (sim.state != 0 && !ended) {
      ended = true;
      _finish();
    }
    frame.value++;
  }

  void _buildInput(PlayerE me) {
    final PInput inp = PInput();
    double mx = 0, my = 0;
    final Set<LogicalKeyboardKey> k = HardwareKeyboard.instance.logicalKeysPressed;
    if (k.contains(LogicalKeyboardKey.keyW) || k.contains(LogicalKeyboardKey.arrowUp)) my -= 1;
    if (k.contains(LogicalKeyboardKey.keyS) || k.contains(LogicalKeyboardKey.arrowDown)) my += 1;
    if (k.contains(LogicalKeyboardKey.keyA) || k.contains(LogicalKeyboardKey.arrowLeft)) mx -= 1;
    if (k.contains(LogicalKeyboardKey.keyD) || k.contains(LogicalKeyboardKey.arrowRight)) mx += 1;
    mx += moveStick.dx;
    my += moveStick.dy;
    inp.mx = mx;
    inp.my = my;
    bool fire = mouseFire;
    double aim = me.ang;
    if (touch) {
      if (aimActive) {
        aim = aimAngle;
        fire = aimStick.distance > 0.35;
      }
    } else {
      final double wx = camX + (mouse.dx - _size.width / 2) / zoom;
      final double wy = camY + (mouse.dy - _size.height / 2) / zoom;
      aim = math.atan2(wy - me.y, wx - me.x);
    }
    inp.aim = aim;
    inp.fire = fire && !paused;
    inp.crouch = HardwareKeyboard.instance.isShiftPressed || crouchToggle;
    inp.melee = pulses.melee;
    inp.ability = pulses.ability;
    inp.gadget = pulses.gadget;
    inp.throwIt = pulses.throwIt;
    inp.reload = pulses.reload;
    pulses.clearPulses();
    if (paused && role == 0) {
      inp.fire = false;
      return;
    }
    if (role == 2) {
      NetCtx.client!.send(inp.toJson());
    } else {
      me.input.mx = inp.mx;
      me.input.my = inp.my;
      me.input.aim = inp.aim;
      me.input.fire = inp.fire;
      me.input.crouch = inp.crouch;
      me.input.mergePulses(inp);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyDownEvent) {
      final LogicalKeyboardKey k = e.logicalKey;
      if (k == LogicalKeyboardKey.keyR) pulses.reload = true;
      if (k == LogicalKeyboardKey.keyQ) pulses.ability = true;
      if (k == LogicalKeyboardKey.keyF) pulses.gadget = true;
      if (k == LogicalKeyboardKey.keyG) pulses.throwIt = true;
      if (k == LogicalKeyboardKey.keyE || k == LogicalKeyboardKey.space) pulses.melee = true;
      if (k == LogicalKeyboardKey.keyC) crouchToggle = !crouchToggle;
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        if (!ended) {
          setState(() => paused = !paused);
          Audio.I.sfx('click');
        }
      }
    }
    return KeyEventResult.handled;
  }

  // ------------------------------------------------------------ result
  void _finish() {
    final GameConfig cfg = widget.cfg;
    final Diff d = kDiffs[cfg.diff];
    final PlayerE? me = sim.local;
    final int myKills = me?.kills ?? 0;
    int credits = sim.pendingCredits;
    int xp = sim.pendingXp + myKills * 6;
    int stars = 0;
    final bool win = sim.state == 1;
    if (cfg.mode == 0) {
      if (win) {
        stars = sim.starsEarned();
        credits += ((150 + cfg.stage * 6 + cfg.mapIndex * 10) * d.reward * (0.7 + 0.15 * stars)).round();
        xp += ((60 + cfg.stage * 3 + cfg.mapIndex * 4) * d.reward).round();
        final List<int> cl = Save.I.cleared;
        if (cfg.stage > cl[cfg.mapIndex]) cl[cfg.mapIndex] = cfg.stage;
        Save.I.setStars(cfg.mapIndex, cfg.stage, stars);
        Quests.report('stages', 1);
        if (sim.alerts == 0) Quests.report('ghost', 1);
      } else {
        credits = (credits * 0.5).round();
        xp = (xp * 0.5).round();
      }
    } else {
      final int w = math.max(0, sim.wave - 1);
      credits += (w * 45 * d.reward).round();
      xp += (w * 30 * d.reward).round();
      if (w > Save.I.bestWave) Save.I.bestWave = w;
    }
    if (widget.cfg.coop) Quests.report('coop', 1);
    Quests.report('credits', credits);
    Save.I.credits = Save.I.credits + credits;
    final int lv = Save.I.addXp(xp);
    if (lv > 0) {
      Quests.report('levelup', lv);
      Audio.I.sfx('levelup');
    }
    Audio.I.music('result');
    Save.I.flush();
    setState(() {
      result = {'win': win, 'stars': stars, 'credits': credits, 'xp': xp, 'kills': myKills, 'levels': lv};
    });
  }

  void _exit() {
    NetCtx.reset();
    Audio.I.music('menu');
    Navigator.of(context).pop();
  }

  void _next() {
    final GameConfig c = widget.cfg;
    int map = c.mapIndex, stage = c.stage + 1;
    if (stage > c.stageCount) {
      map += 1;
      stage = 1;
      if (map >= Maps.all.length) {
        _exit();
        return;
      }
    }
    final MapDef m = Maps.all[map];
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => GameScreen(
        cfg: GameConfig(mode: 0, mapIndex: map, stage: stage, stageCount: m.stages, diff: c.diff, seed: 1),
        loadouts: {0: Loadout.fromSave()},
        names: {0: Save.I.name},
      ),
    ));
  }

  void _retry() {
    final GameConfig c = widget.cfg;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (BuildContext ctx) => GameScreen(
        cfg: GameConfig(mode: c.mode, mapIndex: c.mapIndex, stage: c.stage, stageCount: c.stageCount, diff: c.diff, seed: c.mode == 1 ? math.Random().nextInt(100000) : c.seed),
        loadouts: {0: Loadout.fromSave()},
        names: {0: Save.I.name},
      ),
    ));
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool did, Object? r) {
        if (!did && !ended) setState(() => paused = true);
      },
      child: Scaffold(
        backgroundColor: KJ.black,
        body: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
            _size = Size(bc.maxWidth, bc.maxHeight);
            return Stack(children: [
              Positioned.fill(
                child: Listener(
                  onPointerHover: (PointerHoverEvent e) => mouse = e.localPosition,
                  onPointerMove: (PointerMoveEvent e) {
                    if (!touch) mouse = e.localPosition;
                  },
                  onPointerDown: (PointerDownEvent e) {
                    if (touch) return;
                    mouse = e.localPosition;
                    if ((e.buttons & kPrimaryButton) != 0) mouseFire = true;
                    if ((e.buttons & kSecondaryButton) != 0) pulses.melee = true;
                    _focus.requestFocus();
                  },
                  onPointerUp: (PointerUpEvent e) {
                    if (!touch) mouseFire = false;
                  },
                  child: MouseRegion(
                    cursor: touch ? MouseCursor.defer : SystemMouseCursors.precise,
                    child: ValueListenableBuilder<int>(
                      valueListenable: frame,
                      builder: (BuildContext c2, int f, Widget? w) => Stack(children: [
                        Positioned.fill(
                          child: CustomPaint(painter: GamePainter(sim, camX, camY, zoom, clock, localId, frame)),
                        ),
                        _hud(),
                      ]),
                    ),
                  ),
                ),
              ),
              if (paused && result == null) _pauseOverlay(),
              if (result != null) _resultOverlay(),
              if (disconnected) _disconnectedOverlay(),
            ]);
          }),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ HUD
  Widget _chip(String key, String label, double cd, {String? extra}) {
    final bool ready = cd <= 0;
    return Container(
      margin: const EdgeInsets.only(right: 6, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.mix(KJ.black, KJ.maroon, ready ? 0.7 : 0.25), KJ.black.withOpacity(0.85)],
        ),
        border: Border.all(color: ready ? KJ.lime : KJ.dark(KJ.lime, 0.6), width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '[$key] $label ${extra ?? (ready ? 'READY' : '${cd.ceil()}s')}',
        style: KJ.t(11, color: ready ? KJ.lime : KJ.dark(KJ.lime, 0.5), ls: 0.3),
      ),
    );
  }

  BoxDecoration _plaque({double radius = 10, double glow = 0.12}) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KJ.mix(KJ.black, KJ.maroon, 0.5).withOpacity(0.92), KJ.black.withOpacity(0.88)],
        ),
        border: Border.all(color: KJ.gold, width: 1.8),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [BoxShadow(color: KJ.gold.withOpacity(glow), blurRadius: 10)],
      );

  /// One layout tree for all HUD pieces so that nothing overlaps:
  /// top row (player | objective + messages | minimap + menu + team),
  /// bottom row (touch controls or skill chips).
  Widget _hud() {
    final PlayerE? p = sim.local;
    if (p == null) return const SizedBox();
    final Rs rs = Rs.of(context);
    final double u = rs.u;
    final double w = rs.size.width;
    final bool tc = touch && !paused && result == null;
    final double leftW = (w * 0.27).clamp(176.0, 260.0).toDouble();
    final double sd = (116 * u).clamp(96.0, 150.0).toDouble();
    final double bs = (50 * u).clamp(42.0, 60.0).toDouble();
    final double hpF = (p.hp / p.maxHp).clamp(0.0, 1.0).toDouble();
    final String reloadTxt = p.reloadT > 0 ? ' RELOADING' : '';

    // minimap keeps the level's aspect ratio inside a bounded box
    final double maxW = (w * 0.16).clamp(110.0, 170.0).toDouble();
    final double maxH = (rs.size.height * 0.26).clamp(80.0, 150.0).toDouble();
    final double ar = sim.lv.w / sim.lv.h;
    double mw = maxW;
    double mh = mw / ar;
    if (mh > maxH) {
      mh = maxH;
      mw = mh * ar;
    }
    final double rightW = math.max(mw + 6, 120.0);

    final Widget card = Container(
      width: leftW,
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: _plaque(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(13, color: KJ.lime))),
          Text('LV ${p.lo.level}', style: KJ.t(12, ls: 0.4)),
        ]),
        const SizedBox(height: 4),
        KjBar(hpF, color: hpF < 0.3 ? KJ.maroon : KJ.lime, height: 12),
        const SizedBox(height: 2),
        Text('HP ${p.hp.round()} / ${p.maxHp.round()}', style: KJ.t(11, ls: 0.3)),
        const SizedBox(height: 4),
        Text(p.wpn.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(12, color: KJ.gold)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text('AMMO ${p.mag} / ${p.reserve}$reloadTxt', style: KJ.t(15, color: p.mag == 0 ? KJ.lime : KJ.gold)),
        ),
      ]),
    );

    final Widget center = Column(mainAxisSize: MainAxisSize.min, children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          decoration: _plaque(radius: 20),
          child: Text(sim.objectiveText, maxLines: 1, style: KJ.t(14)),
        ),
      ),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: sim.cfg.mode == 1
            ? Text('SCORE ${sim.score}   KILLS ${sim.kills}${sim.waveT > 0 ? '   NEXT WAVE ${sim.waveT.ceil()}s' : '   ROBOTS ${sim.enemiesAlive}'}', style: KJ.t(12, color: KJ.lime))
            : Text('TIME ${sim.time.floor()}s   ALERTS ${sim.alerts}   KILLS ${sim.kills}', style: KJ.t(12, color: KJ.lime)),
      ),
      const SizedBox(height: 5),
      for (final FloatMsg m in sim.msgs.reversed.take(3))
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(m.text, maxLines: 1, style: KJ.t(m.text.startsWith('FATALITY') ? 22 : 15, color: m.color.withOpacity(math.min(1.0, m.life)))),
        ),
    ]);

    final Widget right = SizedBox(
      width: rightW,
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: _plaque(radius: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(width: mw, height: mh, child: CustomPaint(painter: MiniMapPainter(sim, localId, frame))),
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!ended) setState(() => paused = true);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: _plaque(radius: 16),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.pause, color: KJ.gold, size: 16),
              const SizedBox(width: 4),
              Text(sim.players.length > 1 ? 'MENU' : 'PAUSE', style: KJ.t(12)),
            ]),
          ),
        ),
        if (sim.players.length > 1) ...[
          const SizedBox(height: 6),
          for (final PlayerE o in sim.players)
            SizedBox(
              width: rightW,
              child: Text('${o.name}  ${o.down ? 'DOWN' : '${o.hp.round()} HP'}  K${o.kills}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: KJ.t(11, color: o.down ? KJ.gold.withOpacity(0.6) : (o.id == localId ? KJ.lime : KJ.gold))),
            ),
        ],
      ]),
    );

    final Widget bottom;
    if (tc) {
      bottom = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        _Stick(size: sd, color: KJ.lime, onChange: (Offset v, bool active) => moveStick = active ? v : Offset.zero),
        const SizedBox(width: 8),
        SizedBox(
          width: bs * 2 + 6,
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            _tbtn('RELOAD', () => pulses.reload = true, bs),
            _tbtn(crouchToggle ? 'CROUCH*' : 'CROUCH', () => setState(() => crouchToggle = !crouchToggle), bs, on: crouchToggle),
          ]),
        ),
        const Expanded(child: SizedBox()),
        SizedBox(
          width: bs * 2 + 6,
          child: Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.end, children: [
            _tbtn('THROW', () => pulses.throwIt = true, bs, cd: p.throwT, sub: 'x${p.throwCount}'),
            _tbtn('GADGET', () => pulses.gadget = true, bs, cd: p.gadgetCd),
            _tbtn('SKILL', () => pulses.ability = true, bs, cd: p.abilityCd),
            _tbtn('MELEE', () => pulses.melee = true, bs, cd: p.meleeT),
          ]),
        ),
        const SizedBox(width: 8),
        _Stick(
          size: sd,
          color: KJ.gold,
          onChange: (Offset v, bool active) {
            aimActive = active;
            aimStick = v;
            if (active && v.distance > 0.1) aimAngle = math.atan2(v.dy, v.dx);
          },
        ),
      ]);
    } else {
      bottom = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Wrap(children: [
            _chip('Q', p.ability.name.split(' ').last, p.abilityCd),
            _chip('F', p.gadget.name.split(' ').last, p.gadgetCd),
            _chip('G', p.thrown.name.split(' ').last, p.throwT, extra: 'x${p.throwCount}'),
            _chip('E', p.melee.name.split(' ').last, p.meleeT),
          ]),
        ),
      ]);
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            card,
            const SizedBox(width: 8),
            Expanded(child: center),
            const SizedBox(width: 8),
            right,
          ]),
          const Expanded(child: SizedBox()),
          bottom,
        ]),
      ),
    );
  }

  Widget _tbtn(String label, VoidCallback f, double s, {double cd = 0, String? sub, bool on = false}) {
    final bool cool = cd > 0;
    final Color edge = on ? KJ.lime : (cool ? KJ.dark(KJ.gold, 0.55) : KJ.gold);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => f(),
      child: Container(
        width: s,
        height: s,
        padding: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [KJ.mix(KJ.black, KJ.maroon, on ? 0.9 : (cool ? 0.25 : 0.6)), KJ.black.withOpacity(0.88)],
          ),
          border: Border.all(color: edge, width: 2),
          borderRadius: BorderRadius.circular(s * 0.28),
          boxShadow: [BoxShadow(color: edge.withOpacity(0.3), blurRadius: 8)],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: KJ.t(10, color: cool ? KJ.dark(KJ.gold, 0.35) : KJ.gold, ls: 0.2)),
            if (cool) Text('${cd.ceil()}s', style: KJ.t(11, color: KJ.lime)) else if (sub != null) Text(sub, style: KJ.t(10, color: KJ.lime)),
          ]),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ overlays
  Widget _pauseOverlay() {
    final Rs rs = Rs.of(context);
    return Positioned.fill(
      child: Container(
        color: KJ.black.withOpacity(0.72),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.min(400.0, rs.size.width - 24)),
            child: KPanel(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Text(sim.players.length > 1 ? 'MENU' : 'PAUSED', style: KJ.t(rs.compact ? 22 : 28, ls: 3))),
                if (!touch) ...[
                  const SizedBox(height: 4),
                  Text('WASD move  |  Mouse aim/fire  |  RMB or E melee/takedown\nShift or C crouch  |  Q skill  |  F gadget  |  G throw  |  R reload',
                      textAlign: TextAlign.center, style: KJ.t(11, color: KJ.lime, ls: 0.3)),
                ],
                SizedBox(height: rs.compact ? 10 : 16),
                KButton('RESUME', primary: true, icon: Icons.play_arrow, width: double.infinity, onTap: () => setState(() => paused = false)),
                const SizedBox(height: 8),
                KButton('QUIT TO MENU', icon: Icons.exit_to_app, width: double.infinity, color: KJ.maroon, onTap: _exit),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _disconnectedOverlay() {
    return Positioned.fill(
      child: Container(
        color: KJ.black.withOpacity(0.85),
        alignment: Alignment.center,
        child: KPanel(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.link_off, color: KJ.gold, size: 34),
            const SizedBox(height: 6),
            Text('CONNECTION LOST', style: KJ.t(24, color: KJ.gold)),
            const SizedBox(height: 12),
            KButton('LEAVE', icon: Icons.exit_to_app, onTap: _exit),
          ]),
        ),
      ),
    );
  }

  Widget _resultOverlay() {
    final Rs rs = Rs.of(context);
    final Map<String, dynamic> r = result!;
    final bool win = r['win'] as bool;
    final bool single = role == 0;
    final bool campaign = widget.cfg.mode == 0;
    final Color tcol = (win || !campaign) ? KJ.gold : KJ.lime;
    return Positioned.fill(
      child: Container(
        color: KJ.black.withOpacity(0.84),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.min(460.0, rs.size.width - 24)),
            child: KPanel(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(campaign ? (win ? 'MISSION COMPLETE' : 'MISSION FAILED') : 'RUN OVER', style: KJ.t(rs.compact ? 24 : 30, color: tcol, ls: 3)),
                  ),
                ),
                if (campaign && win)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (int i = 0; i < 3; i++) Icon(Icons.star, size: rs.compact ? 28 : 36, color: i < (r['stars'] as int) ? KJ.gold : KJ.dark(KJ.gold, 0.75)),
                    ]),
                  ),
                if (!campaign) Center(child: Text('REACHED WAVE ${math.max(1, sim.wave)}   -   SCORE ${sim.score}', style: KJ.t(15, color: KJ.lime))),
                const SizedBox(height: 8),
                Center(child: Text('Kills ${r['kills']}   |   Alerts ${sim.alerts}   |   Time ${sim.time.floor()}s', style: KJ.t(13, color: KJ.lime))),
                const SizedBox(height: 6),
                Center(child: Text('+${r['credits']} credits    +${r['xp']} XP${(r['levels'] as int) > 0 ? '    LEVEL UP x${r['levels']}!' : ''}', textAlign: TextAlign.center, style: KJ.t(16))),
                SizedBox(height: rs.compact ? 10 : 16),
                if (single && campaign && win) KButton('NEXT STAGE', primary: true, icon: Icons.skip_next, width: double.infinity, onTap: _next),
                if (single && !(campaign && win)) KButton('RETRY', primary: true, icon: Icons.replay, width: double.infinity, onTap: _retry),
                const SizedBox(height: 8),
                KButton('EXIT', icon: Icons.exit_to_app, width: double.infinity, onTap: _exit),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stick extends StatefulWidget {
  final Color color;
  final double size;
  final void Function(Offset v, bool active) onChange;
  const _Stick({required this.color, required this.size, required this.onChange});
  @override
  State<_Stick> createState() => _StickState();
}

class _StickState extends State<_Stick> {
  Offset knob = Offset.zero;
  bool active = false;

  double get half => widget.size / 2;
  double get travel => half * 0.76;

  void _upd(Offset local) {
    Offset d = local - Offset(half, half);
    if (d.distance > travel) d = d / d.distance * travel;
    setState(() => knob = d);
    widget.onChange(d / travel, true);
  }

  void _release() {
    active = false;
    setState(() => knob = Offset.zero);
    widget.onChange(Offset.zero, false);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (PointerDownEvent e) {
        active = true;
        _upd(e.localPosition);
      },
      onPointerMove: (PointerMoveEvent e) {
        if (active) _upd(e.localPosition);
      },
      onPointerUp: (PointerUpEvent e) => _release(),
      onPointerCancel: (PointerCancelEvent e) => _release(),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(painter: _StickPainter(knob, widget.color, widget.size)),
      ),
    );
  }
}

class _StickPainter extends CustomPainter {
  final Offset knob;
  final Color color;
  final double d;
  _StickPainter(this.knob, this.color, this.d);
  @override
  void paint(Canvas c, Size s) {
    final Offset ctr = Offset(s.width / 2, s.height / 2);
    final double ring = d / 2 * 0.76;
    c.drawCircle(ctr, ring, Paint()..color = KJ.black.withOpacity(0.55));
    c.drawCircle(
        ctr,
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color.withOpacity(0.85));
    c.drawCircle(
        ctr,
        ring + 6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = KJ.gold.withOpacity(0.5));
    // eight gold studs around the ring
    final Paint stud = Paint()..color = KJ.gold.withOpacity(0.8);
    for (int i = 0; i < 8; i++) {
      final double a = i * math.pi / 4;
      c.drawCircle(ctr + Offset(math.cos(a), math.sin(a)) * (ring + 6), 2, stud);
    }
    final Offset kc = ctr + knob;
    c.drawCircle(
      kc,
      ring * 0.42,
      Paint()
        ..shader = RadialGradient(colors: [KJ.mix(color, KJ.gold, 0.35), KJ.dark(color, 0.35)]).createShader(Rect.fromCircle(center: kc, radius: ring * 0.42)),
    );
    c.drawCircle(
        kc,
        ring * 0.42,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = KJ.gold);
  }

  @override
  bool shouldRepaint(covariant _StickPainter old) => old.knob != knob || old.color != color || old.d != d;
}
