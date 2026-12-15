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
              if (touch && !paused && result == null) ..._touchControls(),
              if (paused && result == null) _pauseOverlay(),
              if (result != null) _resultOverlay(),
              if (disconnected) _disconnectedOverlay(),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _bar(double f, Color c, double w, double h) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: KJ.black, border: Border.all(color: KJ.gold, width: 1.5)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(widthFactor: f.clamp(0.0, 1.0), child: Container(color: c)),
    );
  }

  Widget _chip(String key, String label, double cd, {String? extra}) {
    final bool ready = cd <= 0;
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: KJ.black.withOpacity(0.75),
        border: Border.all(color: ready ? KJ.lime : KJ.dark(KJ.lime, 0.6), width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '[$key] $label ${extra ?? (ready ? 'READY' : '${cd.ceil()}s')}',
        style: KJ.t(11, color: ready ? KJ.lime : KJ.dark(KJ.lime, 0.5), ls: 0.3),
      ),
    );
  }

  Widget _hud() {
    final PlayerE? p = sim.local;
    if (p == null) return const SizedBox();
    final String reloadTxt = p.reloadT > 0 ? ' RELOADING' : '';
    return Stack(children: [
      Positioned(
        left: 12,
        top: 10,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p.name}  LV ${p.lo.level}', style: KJ.t(13, color: KJ.lime)),
          const SizedBox(height: 3),
          _bar(p.hp / p.maxHp, p.hp / p.maxHp < 0.3 ? KJ.maroon : KJ.lime, 200, 14),
          Text('HP ${p.hp.round()} / ${p.maxHp.round()}', style: KJ.t(11, ls: 0.3)),
          const SizedBox(height: 4),
          Text(p.wpn.name, style: KJ.t(12, color: KJ.gold)),
          Text('AMMO ${p.mag} / ${p.reserve}$reloadTxt', style: KJ.t(15, color: p.mag == 0 ? KJ.maroon : KJ.gold)),
          const SizedBox(height: 4),
          Row(children: [
            _chip('Q', p.ability.name.split(' ').last, p.abilityCd),
            _chip('F', p.gadget.name.split(' ').last, p.gadgetCd),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            _chip('G', p.thrown.name.split(' ').last, p.throwT, extra: 'x${p.throwCount}'),
            _chip('E', p.melee.name.split(' ').last, p.meleeT),
          ]),
        ]),
      ),
      Positioned(
        top: 8,
        left: 0,
        right: 0,
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: KJ.black.withOpacity(0.7), border: Border.all(color: KJ.gold, width: 1.5)),
            child: Text(sim.objectiveText, style: KJ.t(14)),
          ),
          if (sim.cfg.mode == 1)
            Text('SCORE ${sim.score}   KILLS ${sim.kills}${sim.waveT > 0 ? '   NEXT WAVE ${sim.waveT.ceil()}s' : '   ROBOTS ${sim.enemiesAlive}'}', style: KJ.t(12, color: KJ.lime))
          else
            Text('TIME ${sim.time.floor()}s   ALERTS ${sim.alerts}   KILLS ${sim.kills}', style: KJ.t(12, color: KJ.lime)),
          const SizedBox(height: 6),
          for (final FloatMsg m in sim.msgs.reversed.take(3))
            Text(m.text, style: KJ.t(m.text.startsWith('FATALITY') ? 22 : 15, color: m.color.withOpacity(math.min(1.0, m.life))))
        ]),
      ),
      Positioned(
        right: 10,
        top: 10,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          SizedBox(
            width: 150,
            height: 150 * sim.lv.h / sim.lv.w,
            child: CustomPaint(painter: MiniMapPainter(sim, localId, frame)),
          ),
          const SizedBox(height: 6),
          if (touch || true)
            GestureDetector(
              onTap: () {
                if (!ended) setState(() => paused = true);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: KJ.black.withOpacity(0.7), border: Border.all(color: KJ.gold, width: 1.5)),
                child: Text(sim.players.length > 1 ? 'MENU' : 'PAUSE', style: KJ.t(12)),
              ),
            ),
        ]),
      ),
      if (sim.players.length > 1)
        Positioned(
          right: 10,
          bottom: 10,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final PlayerE o in sim.players)
              Text('${o.name}  ${o.down ? 'DOWN' : '${o.hp.round()} HP'}  K${o.kills}',
                  style: KJ.t(12, color: o.down ? KJ.maroon : (o.id == localId ? KJ.lime : KJ.gold))),
          ]),
        ),
    ]);
  }

  // ------------------------------------------------------------ touch controls
  List<Widget> _touchControls() {
    return [
      Positioned(
        left: 24,
        bottom: 24,
        child: _Stick(
          color: KJ.lime,
          onChange: (Offset v, bool active) => moveStick = active ? v : Offset.zero,
        ),
      ),
      Positioned(
        right: 24,
        bottom: 24,
        child: _Stick(
          color: KJ.gold,
          onChange: (Offset v, bool active) {
            aimActive = active;
            aimStick = v;
            if (active && v.distance > 0.1) aimAngle = math.atan2(v.dy, v.dx);
          },
        ),
      ),
      Positioned(right: 170, bottom: 30, child: _tbtn('MELEE', () => pulses.melee = true)),
      Positioned(right: 170, bottom: 90, child: _tbtn('SKILL', () => pulses.ability = true)),
      Positioned(right: 230, bottom: 60, child: _tbtn('GADGET', () => pulses.gadget = true)),
      Positioned(right: 230, bottom: 120, child: _tbtn('THROW', () => pulses.throwIt = true)),
      Positioned(left: 180, bottom: 30, child: _tbtn('RELOAD', () => pulses.reload = true)),
      Positioned(left: 180, bottom: 90, child: _tbtn(crouchToggle ? 'CROUCH*' : 'CROUCH', () => setState(() => crouchToggle = !crouchToggle))),
    ];
  }

  Widget _tbtn(String label, VoidCallback f) {
    return GestureDetector(
      onTapDown: (_) => f(),
      child: Container(
        width: 56,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KJ.black.withOpacity(0.7),
          border: Border.all(color: KJ.gold, width: 2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: KJ.t(10, ls: 0.2)),
      ),
    );
  }

  // ------------------------------------------------------------ overlays
  Widget _pauseOverlay() {
    return Positioned.fill(
      child: Container(
        color: KJ.black.withOpacity(0.7),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: KPanel(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(sim.players.length > 1 ? 'MENU' : 'PAUSED', style: KJ.t(26)),
              const SizedBox(height: 4),
              Text('WASD move  |  Mouse aim/fire  |  RMB or E melee/takedown\nShift or C crouch  |  Q skill  |  F gadget  |  G throw  |  R reload',
                  textAlign: TextAlign.center, style: KJ.t(11, color: KJ.lime, ls: 0.3)),
              const SizedBox(height: 14),
              KButton('RESUME', primary: true, width: 280, onTap: () => setState(() => paused = false)),
              const SizedBox(height: 8),
              KButton('QUIT TO MENU', width: 280, color: KJ.maroon, onTap: _exit),
            ]),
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
            Text('CONNECTION LOST', style: KJ.t(24, color: KJ.maroon)),
            const SizedBox(height: 12),
            KButton('LEAVE', onTap: _exit),
          ]),
        ),
      ),
    );
  }

  Widget _resultOverlay() {
    final Map<String, dynamic> r = result!;
    final bool win = r['win'] as bool;
    final bool single = role == 0;
    final bool campaign = widget.cfg.mode == 0;
    return Positioned.fill(
      child: Container(
        color: KJ.black.withOpacity(0.82),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: KPanel(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(campaign ? (win ? 'MISSION COMPLETE' : 'MISSION FAILED') : 'RUN OVER',
                  style: KJ.t(28, color: win || !campaign ? KJ.gold : KJ.maroon)),
              if (campaign && win)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (int i = 0; i < 3; i++) Icon(Icons.star, size: 34, color: i < (r['stars'] as int) ? KJ.gold : KJ.dark(KJ.gold, 0.75)),
                  ]),
                ),
              if (!campaign) Text('REACHED WAVE ${math.max(1, sim.wave)}   -   SCORE ${sim.score}', style: KJ.t(15, color: KJ.lime)),
              const SizedBox(height: 8),
              Text('Kills ${r['kills']}   |   Alerts ${sim.alerts}   |   Time ${sim.time.floor()}s', style: KJ.t(13, color: KJ.lime)),
              const SizedBox(height: 6),
              Text('+${r['credits']} credits    +${r['xp']} XP${(r['levels'] as int) > 0 ? '    LEVEL UP x${r['levels']}!' : ''}', style: KJ.t(16)),
              const SizedBox(height: 16),
              if (single && campaign && win) KButton('NEXT STAGE', primary: true, width: 300, onTap: _next),
              if (single && !(campaign && win)) ...[const SizedBox(height: 0), KButton('RETRY', primary: true, width: 300, onTap: _retry)],
              const SizedBox(height: 8),
              KButton('EXIT', width: 300, onTap: _exit),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Stick extends StatefulWidget {
  final Color color;
  final void Function(Offset v, bool active) onChange;
  const _Stick({required this.color, required this.onChange});
  @override
  State<_Stick> createState() => _StickState();
}

class _StickState extends State<_Stick> {
  Offset knob = Offset.zero;
  bool active = false;
  static const double r = 62;

  void _upd(Offset local) {
    Offset d = local - const Offset(r + 20, r + 20);
    if (d.distance > r) d = d / d.distance * r;
    setState(() => knob = d);
    widget.onChange(d / r, true);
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
      onPointerUp: (PointerUpEvent e) {
        active = false;
        setState(() => knob = Offset.zero);
        widget.onChange(Offset.zero, false);
      },
      onPointerCancel: (PointerCancelEvent e) {
        active = false;
        setState(() => knob = Offset.zero);
        widget.onChange(Offset.zero, false);
      },
      child: SizedBox(
        width: (r + 20) * 2,
        height: (r + 20) * 2,
        child: CustomPaint(painter: _StickPainter(knob, widget.color)),
      ),
    );
  }
}

class _StickPainter extends CustomPainter {
  final Offset knob;
  final Color color;
  _StickPainter(this.knob, this.color);
  @override
  void paint(Canvas c, Size s) {
    final Offset ctr = Offset(s.width / 2, s.height / 2);
    c.drawCircle(ctr, 62, Paint()..color = KJ.black.withOpacity(0.55));
    c.drawCircle(
        ctr,
        62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color.withOpacity(0.8));
    c.drawCircle(ctr + knob, 26, Paint()..color = color.withOpacity(0.7));
  }

  @override
  bool shouldRepaint(covariant _StickPainter old) => old.knob != knob;
}
