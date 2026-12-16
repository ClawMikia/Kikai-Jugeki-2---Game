import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../data/enemies.dart';
import '../data/maps.dart';
import '../game/sim_types.dart';
import '../net/net.dart';
import '../ui/kj_ui.dart';
import 'game_screen.dart';

class MultiplayerScreen extends StatefulWidget {
  const MultiplayerScreen({super.key});
  @override
  State<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends State<MultiplayerScreen> {
  final TextEditingController _ip = TextEditingController();
  final TextEditingController _room = TextEditingController();
  late final TextEditingController _server = TextEditingController(text: Save.I.server);
  List<LanFound> found = [];
  bool scanning = false;
  bool busy = false;

  @override
  void dispose() {
    _ip.dispose();
    _room.dispose();
    _server.dispose();
    super.dispose();
  }

  InputDecoration _dec(String l) => kjInput(l);

  Future<void> _open(Widget lobby) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext c) => lobby));
    NetCtx.reset();
    Audio.I.music('menu');
  }

  Future<void> _hostLan() async {
    setState(() => busy = true);
    try {
      final LanHost h = await LanHost.start(Save.I.name);
      NetCtx.host = h;
      NetCtx.myPid = 0;
      if (!mounted) return;
      setState(() => busy = false);
      await _open(const LobbyScreen(isHost: true, title: 'LAN HOST'));
    } catch (e) {
      if (mounted) toast(context, 'Could not host: $e', c: KJ.maroon);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _scan() async {
    setState(() => scanning = true);
    final List<LanFound> f = await LanScanner.scan();
    if (mounted) {
      setState(() {
        found = f;
        scanning = false;
      });
      if (f.isEmpty) toast(context, 'No LAN games found. You can also join by IP.');
    }
  }

  Future<void> _joinLan(String ip) async {
    if (ip.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final LanClient c = await LanClient.connect(ip.trim());
      NetCtx.client = c;
      if (!mounted) return;
      setState(() => busy = false);
      await _open(const LobbyScreen(isHost: false, title: 'LAN LOBBY'));
    } catch (e) {
      if (mounted) toast(context, 'Could not connect: $e', c: KJ.maroon);
    }
    if (mounted) setState(() => busy = false);
  }

  String _code() {
    const String a = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    final math.Random r = math.Random();
    return List<String>.generate(4, (int i) => a[r.nextInt(a.length)]).join();
  }

  Future<void> _hostOnline() async {
    Save.I.server = _server.text.trim();
    Save.I.flush();
    setState(() => busy = true);
    final String code = _code();
    try {
      final WsHost h = await WsHost.connect(_server.text.trim(), code);
      NetCtx.host = h;
      NetCtx.myPid = 0;
      if (!mounted) return;
      setState(() => busy = false);
      await _open(LobbyScreen(isHost: true, title: 'ONLINE HOST  -  ROOM $code'));
    } catch (e) {
      if (mounted) toast(context, 'Could not reach relay server: $e', c: KJ.maroon);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _joinOnline() async {
    if (_room.text.trim().isEmpty) return;
    Save.I.server = _server.text.trim();
    Save.I.flush();
    setState(() => busy = true);
    try {
      final WsClient c = await WsClient.connect(_server.text.trim(), _room.text.trim().toUpperCase());
      NetCtx.client = c;
      if (!mounted) return;
      setState(() => busy = false);
      await _open(LobbyScreen(isHost: false, title: 'ONLINE LOBBY  -  ROOM ${_room.text.trim().toUpperCase()}'));
    } catch (e) {
      if (mounted) toast(context, 'Could not join: $e', c: KJ.maroon);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    final Widget lan = KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const KSectionTitle('LAN CO-OP'),
          const SizedBox(height: 4),
          Text('Same Wi-Fi or network. Up to 4 players.', style: KJ.t(11, color: KJ.lime, w: FontWeight.w500)),
          const SizedBox(height: 10),
          KButton('HOST LAN GAME', primary: true, icon: Icons.dns, fontSize: 16, onTap: busy ? null : _hostLan),
          const SizedBox(height: 8),
          KButton(scanning ? 'SCANNING...' : 'SCAN FOR GAMES', icon: Icons.wifi_tethering, fontSize: 16, onTap: scanning || busy ? null : _scan),
          for (final LanFound f in found)
            Padding(padding: const EdgeInsets.only(top: 6), child: KButton('JOIN  ${f.name}  (${f.ip})', fontSize: 13, dense: true, icon: Icons.login, onTap: () => _joinLan(f.ip))),
          const SizedBox(height: 10),
          TextField(controller: _ip, style: KJ.t(14), decoration: _dec('HOST IP ADDRESS')),
          const SizedBox(height: 8),
          KButton('JOIN BY IP', icon: Icons.login, fontSize: 16, onTap: busy ? null : () => _joinLan(_ip.text)),
        ]),
      ),
    );
    final Widget online = KPanel(
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const KSectionTitle('ONLINE CO-OP'),
          const SizedBox(height: 4),
          Text('Needs the relay server (server/relay_server.dart).', style: KJ.t(11, color: KJ.lime, w: FontWeight.w500)),
          const SizedBox(height: 10),
          TextField(controller: _server, style: KJ.t(14), decoration: _dec('RELAY SERVER  (ws://host:port)')),
          const SizedBox(height: 8),
          KButton('HOST ONLINE ROOM', primary: true, icon: Icons.public, fontSize: 16, onTap: busy ? null : _hostOnline),
          const SizedBox(height: 10),
          TextField(controller: _room, style: KJ.t(14), decoration: _dec('ROOM CODE'), textCapitalization: TextCapitalization.characters),
          const SizedBox(height: 8),
          KButton('JOIN ONLINE ROOM', icon: Icons.login, fontSize: 16, onTap: busy ? null : _joinOnline),
        ]),
      ),
    );
    return KScaffold(
      title: 'CO-OP MULTIPLAYER',
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        if (bc.maxWidth > 780) {
          return Padding(
            padding: EdgeInsets.all(rs.pad),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: lan),
              SizedBox(width: rs.gap),
              Expanded(child: online),
            ]),
          );
        }
        return SingleChildScrollView(padding: EdgeInsets.all(rs.pad), child: Column(children: [lan, SizedBox(height: rs.gap), online]));
      }),
    );
  }
}

class LobbyScreen extends StatefulWidget {
  final bool isHost;
  final String title;
  const LobbyScreen({super.key, required this.isHost, required this.title});
  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final Map<int, Loadout> players = {};
  bool started = false;
  String status = '';
  // host selections
  int mode = 0; // 0 campaign, 1 endless
  int map = 0, stage = 1, diff = 1;

  bool get host => widget.isHost;

  @override
  void initState() {
    super.initState();
    Audio.I.music('menu');
    if (host) {
      players[0] = Loadout.fromSave();
      final HostNet h = NetCtx.host!;
      h.onMsg = (int pid, Map m) {
        if (m['t'] == 'hello') {
          players[pid] = Loadout.fromJson(m['lo'] as Map);
          _pushLobby();
        }
      };
      h.onLeave = (int pid) {
        players.remove(pid);
        _pushLobby();
      };
      h.onJoin = (int pid) {};
      // default to the furthest unlocked chapter
      final List<int> cl = Save.I.cleared;
      for (int i = 0; i < Maps.all.length; i++) {
        map = i;
        if (cl[i] < Maps.all[i].stages) break;
      }
      stage = math.min(Maps.all[map].stages, cl[map] + 1);
    } else {
      final ClientNet c = NetCtx.client!;
      c.onMsg = (Map m) {
        switch (m['t']) {
          case 'pid':
            NetCtx.myPid = m['pid'] as int;
            c.send({'t': 'hello', 'lo': Loadout.fromSave().toJson()});
            if (mounted) setState(() => status = 'Connected. Waiting for the host to start...');
            break;
          case 'lobby':
            final Map<int, Loadout> np = {};
            for (final dynamic e in m['players'] as List) {
              final Map mm = e as Map;
              np[mm['id'] as int] = Loadout.fromJson(mm['lo'] as Map);
            }
            if (mounted) {
              setState(() {
                players
                  ..clear()
                  ..addAll(np);
              });
            }
            break;
          case 'start':
            _clientStart(m);
            break;
          case 'err':
            if (mounted) {
              toast(context, '${m['m']}', c: KJ.maroon);
              Navigator.of(context).maybePop();
            }
            break;
          case 'closed':
            if (mounted && !started) {
              toast(context, 'Host closed the room.', c: KJ.maroon);
              Navigator.of(context).maybePop();
            }
            break;
        }
      };
      c.onClosed = () {
        if (mounted && !started) {
          toast(context, 'Disconnected.', c: KJ.maroon);
          Navigator.of(context).maybePop();
        }
      };
      status = 'Connecting...';
    }
  }

  List<Map<String, dynamic>> _playerList() => [
        for (final MapEntry<int, Loadout> e in players.entries) {'id': e.key, 'lo': e.value.toJson()},
      ];

  void _pushLobby() {
    if (mounted) setState(() {});
    NetCtx.host?.broadcast({'t': 'lobby', 'players': _playerList()});
  }

  void _clientStart(Map m) {
    if (started || !mounted) return;
    started = true;
    final GameConfig cfg = GameConfig.fromJson(m['cfg'] as Map);
    final Map<int, Loadout> lo = {};
    final Map<int, String> names = {};
    for (final dynamic e in m['players'] as List) {
      final Map mm = e as Map;
      final int id = mm['id'] as int;
      lo[id] = Loadout.fromJson(mm['lo'] as Map);
      names[id] = lo[id]!.name;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (BuildContext c) => GameScreen(cfg: cfg, loadouts: lo, names: names)));
  }

  void _hostStart() {
    if (started) return;
    started = true;
    final MapDef m = Maps.all[map];
    final GameConfig cfg = mode == 0
        ? GameConfig(mode: 0, mapIndex: map, stage: stage, stageCount: m.stages, diff: diff, seed: 1, coop: true)
        : GameConfig(mode: 1, diff: diff, seed: math.Random().nextInt(100000), stageCount: 1, coop: true);
    final Map<int, String> names = {for (final MapEntry<int, Loadout> e in players.entries) e.key: e.value.name};
    NetCtx.host!.broadcast({'t': 'start', 'cfg': cfg.toJson(), 'players': _playerList()});
    Audio.I.sfx('confirm');
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (BuildContext c) => GameScreen(cfg: cfg, loadouts: Map<int, Loadout>.from(players), names: names)));
  }

  Widget _stepper(String label, String value, VoidCallback dec, VoidCallback inc) {
    return Row(children: [
      SizedBox(width: 92, child: Text(label, style: KJ.t(12, color: KJ.lime, ls: 0.8))),
      KButton('', icon: Icons.chevron_left, dense: true, fontSize: 16, onTap: dec),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(value, textAlign: TextAlign.center, style: KJ.t(14), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      KButton('', icon: Icons.chevron_right, dense: true, fontSize: 16, onTap: inc),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final List<int> cl = Save.I.cleared;
    final MapDef md = Maps.all[map];
    final int maxMap = (() {
      int i = 0;
      while (i < Maps.all.length - 1 && cl[i] >= Maps.all[i].stages) {
        i++;
      }
      return i;
    })();
    final int maxStage = map < maxMap ? md.stages : math.min(md.stages, cl[map] + 1);
    final Rs rs = Rs.of(context);
    final Widget playersPanel = KPanel(
      title: 'PLAYERS (${players.length} / $kMaxPlayers)',
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (host) Text('Your address: ${NetCtx.host!.info}', style: KJ.t(11, color: KJ.lime, w: FontWeight.w600)),
          const SizedBox(height: 8),
          for (final MapEntry<int, Loadout> e in players.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Icon(e.key == 0 ? Icons.stars : Icons.smart_toy, size: 18, color: e.key == NetCtx.myPid ? KJ.lime : KJ.gold),
                const SizedBox(width: 8),
                Expanded(child: Text('${e.key == 0 ? '[HOST] ' : ''}${e.value.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(15, color: e.key == NetCtx.myPid ? KJ.lime : KJ.gold))),
                KChip('LV ${e.value.level}', color: e.key == NetCtx.myPid ? KJ.lime : KJ.gold, size: 11),
              ]),
            ),
          if (!host) Padding(padding: const EdgeInsets.only(top: 8), child: Text(status, style: KJ.t(12, color: KJ.lime, w: FontWeight.w500))),
        ]),
      ),
    );
    final Widget setup = host
        ? KPanel(
            title: 'MISSION',
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: KButton('CAMPAIGN', primary: mode == 0, onTap: () => setState(() => mode = 0))),
                  const SizedBox(width: 8),
                  Expanded(child: KButton('ENDLESS', primary: mode == 1, onTap: () => setState(() => mode = 1))),
                ]),
                const SizedBox(height: 8),
                if (mode == 0) ...[
                  _stepper('MAP', '${map + 1}. ${md.name}', () {
                    if (map > 0) setState(() {
                      map--;
                      stage = math.min(stage, maxStage);
                    });
                  }, () {
                    if (map < maxMap) setState(() {
                      map++;
                      stage = 1;
                    });
                  }),
                  const SizedBox(height: 6),
                  _stepper('STAGE', '$stage / ${md.stages}', () {
                    if (stage > 1) setState(() => stage--);
                  }, () {
                    if (stage < maxStage) setState(() => stage++);
                  }),
                  const SizedBox(height: 6),
                ],
                _stepper('DIFFICULTY', kDiffs[diff].name.toUpperCase(), () {
                  if (diff > 0) setState(() => diff--);
                }, () {
                  if (diff < 3) setState(() => diff++);
                }),
                const SizedBox(height: 14),
                KButton('START MISSION', primary: true, icon: Icons.rocket_launch, fontSize: 18, onTap: _hostStart),
              ]),
            ),
          )
        : KPanel(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.hourglass_top, color: KJ.gold, size: 28),
              const SizedBox(height: 6),
              Text('WAITING FOR HOST', style: KJ.t(20)),
              const SizedBox(height: 8),
              Text('The host picks the mission and difficulty.\nYour own gear and level are used in the match.', textAlign: TextAlign.center, style: KJ.t(12, color: KJ.lime, w: FontWeight.w500)),
            ]),
          );
    return KScaffold(
      title: widget.title,
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        if (bc.maxWidth > 760) {
          return Padding(
            padding: EdgeInsets.all(rs.pad),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: playersPanel),
              SizedBox(width: rs.gap),
              Expanded(child: setup),
            ]),
          );
        }
        return SingleChildScrollView(padding: EdgeInsets.all(rs.pad), child: Column(children: [playersPanel, SizedBox(height: rs.gap), setup]));
      }),
    );
  }
}
