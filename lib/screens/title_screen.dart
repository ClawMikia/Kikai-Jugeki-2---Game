import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/audio.dart';
import '../core/palette.dart';
import '../core/save.dart';
import '../game/sim_types.dart';
import '../ui/kj_ui.dart';
import 'campaign_screen.dart';
import 'character_screen.dart';
import 'game_screen.dart';
import 'multiplayer_screen.dart';
import 'quests_screen.dart';
import 'workshop_screen.dart';

Future<void> goTo(BuildContext context, Widget screen) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (BuildContext c) => screen));
  Audio.I.music('menu');
}

class _Entry {
  final String label;
  final IconData icon;
  final bool primary;
  final Color? color;
  final VoidCallback onTap;
  const _Entry(this.label, this.icon, this.onTap, {this.primary = false, this.color});
}

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});
  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    Audio.I.music('menu');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _endless() async {
    final int? d = await pickDifficulty(context, 'ENDLESS SURVIVAL');
    if (d == null || !mounted) return;
    final GameConfig cfg = GameConfig(mode: 1, diff: d, seed: math.Random().nextInt(100000), stageCount: 1);
    await goTo(context, GameScreen(cfg: cfg, loadouts: {0: Loadout.fromSave()}, names: {0: Save.I.name}));
    if (mounted) setState(() {});
  }

  Future<void> _open(Widget w) async {
    await goTo(context, w);
    if (mounted) setState(() {});
  }

  List<_Entry> _entries() => [
        _Entry('CAMPAIGN', Icons.map, () => _open(const CampaignMapScreen()), primary: true),
        _Entry('ENDLESS SURVIVAL', Icons.all_inclusive, _endless),
        _Entry('CO-OP MULTIPLAYER', Icons.groups, () => goTo(context, const MultiplayerScreen())),
        _Entry('WORKSHOP', Icons.build, () => _open(const WorkshopScreen())),
        _Entry('CHARACTER', Icons.smart_toy, () => _open(const CharacterScreen())),
        _Entry('QUESTS', Icons.assignment, () => _open(const QuestsScreen())),
        _Entry('SETTINGS', Icons.settings, () => goTo(context, const SettingsScreen())),
      ];

  void _quit() {
    Save.I.flush();
    SystemNavigator.pop();
    if (Platform.isWindows) exit(0);
  }

  Widget _logo(Rs rs) {
    final double fs = math.min(64.0, rs.size.height * 0.13);
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext ctx, Widget? w) => Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 30, height: 2, color: KJ.gold),
          const SizedBox(width: 10),
          Text('機械銃撃', style: KJ.t(rs.compact ? 12 : 16, ls: 8)),
          const SizedBox(width: 10),
          Container(width: 30, height: 2, color: KJ.gold),
        ]),
        SizedBox(height: rs.compact ? 4 : 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
            Text(
              'KIKAI JUGEKI',
              style: TextStyle(
                fontSize: fs,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
                color: KJ.gold,
                shadows: [
                  Shadow(color: KJ.maroon, blurRadius: 18 + 14 * _c.value, offset: const Offset(0, 4)),
                  Shadow(color: KJ.gold.withOpacity(0.35 + 0.2 * _c.value), blurRadius: 24),
                  const Shadow(color: KJ.black, blurRadius: 3, offset: Offset(3, 4)),
                ],
              ),
            ),
            SizedBox(width: fs * 0.3),
            // seal stamp "2"
            Container(
              width: fs * 1.05,
              height: fs * 1.05,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: KJ.mix(KJ.black, KJ.maroon, 0.85),
                border: Border.all(color: KJ.gold, width: 3),
                borderRadius: BorderRadius.circular(fs * 0.2),
                boxShadow: [BoxShadow(color: KJ.lime.withOpacity(0.25 + 0.25 * _c.value), blurRadius: 18)],
              ),
              child: Text('2', style: TextStyle(color: KJ.lime, fontSize: fs * 0.8, fontWeight: FontWeight.w900, height: 1)),
            ),
          ]),
        ),
        SizedBox(height: rs.compact ? 6 : 10),
        Text(kSubtitle, textAlign: TextAlign.center, style: KJ.t(rs.compact ? 10 : 13, color: KJ.lime, ls: 3)),
        SizedBox(height: rs.compact ? 8 : 16),
        SizedBox(width: math.min(380.0, rs.size.width * 0.38), child: DancheongBar(height: rs.compact ? 10 : 14)),
        SizedBox(height: rs.compact ? 8 : 14),
        Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
          KChip(Save.I.name, color: KJ.gold, size: rs.compact ? 11 : 13),
          KChip('LV ${Save.I.level}', color: KJ.lime, size: rs.compact ? 11 : 13),
          KChip('${Save.I.credits} CR', color: KJ.gold, size: rs.compact ? 11 : 13),
        ]),
      ]),
    );
  }

  Widget _entrance(int i, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + i * 70),
      curve: Curves.easeOutCubic,
      builder: (BuildContext c, double v, Widget? ch) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: ch)),
      child: child,
    );
  }

  Widget _menu(Rs rs) {
    final List<_Entry> items = _entries();
    return LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
      final double w = bc.maxWidth;
      final int cols = w >= 500 ? 2 : 1;
      final double gap = rs.compact ? 8 : 10;
      final double bw = (w - gap * (cols - 1)) / cols;
      return SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: gap, runSpacing: gap, children: [
            for (int i = 0; i < items.length; i++)
              _entrance(
                i,
                SizedBox(
                  width: (i == 0 && cols == 2) ? w : bw,
                  child: KButton(items[i].label, primary: items[i].primary, icon: items[i].icon, color: items[i].color, width: double.infinity, fontSize: items[i].primary ? 20 : 16, onTap: items[i].onTap),
                ),
              ),
          ]),
          SizedBox(height: gap),
          _entrance(7, KButton('QUIT', color: KJ.maroon, icon: Icons.power_settings_new, width: double.infinity, fontSize: 15, onTap: _quit)),
        ]),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    return Scaffold(
      backgroundColor: KJ.black,
      body: KBackdrop(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(rs.pad + 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(flex: 6, child: Center(child: SingleChildScrollView(child: _logo(rs)))),
              SizedBox(width: rs.compact ? 12 : 26),
              Expanded(flex: rs.compact ? 6 : 5, child: Center(child: _menu(rs))),
            ]),
          ),
        ),
      ),
    );
  }
}

// ===================================================================
// Settings
// ===================================================================
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name = TextEditingController(text: Save.I.name);
  late final TextEditingController _server = TextEditingController(text: Save.I.server);

  static const List<List<String>> _keys = [
    ['WASD', 'Move'],
    ['Mouse', 'Aim / fire'],
    ['RMB / E', 'Melee / takedown'],
    ['Shift / C', 'Crouch'],
    ['Q', 'Skill'],
    ['F', 'Gadget'],
    ['G', 'Throw'],
    ['R', 'Reload'],
    ['Esc / P', 'Pause'],
  ];

  @override
  void dispose() {
    Save.I.name = _name.text.trim().isEmpty ? 'Operator' : _name.text.trim();
    Save.I.server = _server.text.trim();
    Save.I.flush();
    _name.dispose();
    _server.dispose();
    super.dispose();
  }

  Widget _vol(String label, double v, Color c, ValueChanged<double> onCh, [ValueChanged<double>? onEnd]) {
    return Row(children: [
      SizedBox(width: 92, child: Text(label, style: KJ.t(12, color: KJ.lime, ls: 1.4))),
      Expanded(child: Slider(value: v, activeColor: c, inactiveColor: KJ.maroon, onChanged: onCh, onChangeEnd: onEnd)),
      SizedBox(width: 44, child: Text('${(v * 100).round()}%', textAlign: TextAlign.right, style: KJ.t(12, color: c))),
    ]);
  }

  Widget _key(String k, String a) => SizedBox(
        width: 200,
        child: Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 70),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [KJ.mix(KJ.black, KJ.maroon, 0.8), KJ.mix(KJ.black, KJ.maroon, 0.3)]),
              border: Border.all(color: KJ.gold, width: 1.5),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(k, style: KJ.t(11, ls: 0.4)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: KJ.t(11, color: KJ.lime, w: FontWeight.w600, ls: 0.3))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final Rs rs = Rs.of(context);
    final Widget audio = KPanel(
      title: 'SOUND',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _vol('MUSIC', Save.I.musicVol, KJ.gold, (double v) {
          setState(() => Save.I.musicVol = v);
          Audio.I.applyVolumes();
        }),
        _vol('EFFECTS', Save.I.sfxVol, KJ.lime, (double v) => setState(() => Save.I.sfxVol = v), (double v) => Audio.I.sfx('confirm')),
      ]),
    );
    final Widget profile = KPanel(
      title: 'PROFILE & ONLINE',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _name, style: KJ.t(15), decoration: kjInput('PLAYER NAME'), maxLength: 14),
        const SizedBox(height: 10),
        TextField(controller: _server, style: KJ.t(15), decoration: kjInput('ONLINE RELAY SERVER (ws://host:port)')),
      ]),
    );
    final Widget about = KPanel(
      title: 'ABOUT & CONTROLS',
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Kikai Jugeki  -  a Korean-themed robot shooter.\nAll music and sounds are synthesized in the game.', style: KJ.t(12, color: KJ.gold, w: FontWeight.w500, ls: 0.3)),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 8, children: [for (final List<String> k in _keys) _key(k[0], k[1])]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.phone_android, color: KJ.lime, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text('Touch: left stick moves, right stick aims and fires, the round buttons trigger actions.', style: KJ.t(12, color: KJ.lime, w: FontWeight.w600, ls: 0.2))),
          ]),
        ]),
      ),
    );
    return KScaffold(
      title: 'SETTINGS',
      child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
        if (bc.maxWidth >= 820) {
          return SingleChildScrollView(
            padding: EdgeInsets.all(rs.pad),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(children: [audio, SizedBox(height: rs.gap), profile])),
              SizedBox(width: rs.gap),
              Expanded(child: about),
            ]),
          );
        }
        return SingleChildScrollView(
          padding: EdgeInsets.all(rs.pad),
          child: Column(children: [audio, SizedBox(height: rs.gap), profile, SizedBox(height: rs.gap), about]),
        );
      }),
    );
  }
}
