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

  @override
  Widget build(BuildContext context) {
    final Widget logo = AnimatedBuilder(
      animation: _c,
      builder: (BuildContext ctx, Widget? w) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          kTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.w900,
            letterSpacing: 6,
            color: KJ.gold,
            shadows: [
              Shadow(color: KJ.maroon, blurRadius: 18 + 14 * _c.value, offset: const Offset(0, 4)),
              const Shadow(color: KJ.black, blurRadius: 3, offset: Offset(3, 4)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(kSubtitle, textAlign: TextAlign.center, style: KJ.t(13, color: KJ.lime, ls: 3)),
        const SizedBox(height: 16),
        SizedBox(width: 380, child: const DancheongBar(height: 14)),
        const SizedBox(height: 14),
        Text('${Save.I.name}   LV ${Save.I.level}   ${Save.I.credits} CR', style: KJ.t(14)),
      ]),
    );

    final List<Widget> buttons = [
      KButton('CAMPAIGN', primary: true, width: 300, icon: Icons.map, onTap: () async {
        await goTo(context, const CampaignMapScreen());
        if (mounted) setState(() {});
      }),
      KButton('ENDLESS SURVIVAL', width: 300, icon: Icons.all_inclusive, onTap: _endless),
      KButton('CO-OP MULTIPLAYER', width: 300, icon: Icons.groups, onTap: () => goTo(context, const MultiplayerScreen())),
      KButton('WORKSHOP', width: 300, icon: Icons.build, onTap: () async {
        await goTo(context, const WorkshopScreen());
        if (mounted) setState(() {});
      }),
      KButton('CHARACTER', width: 300, icon: Icons.smart_toy, onTap: () async {
        await goTo(context, const CharacterScreen());
        if (mounted) setState(() {});
      }),
      KButton('QUESTS', width: 300, icon: Icons.assignment, onTap: () async {
        await goTo(context, const QuestsScreen());
        if (mounted) setState(() {});
      }),
      KButton('SETTINGS', width: 300, icon: Icons.settings, onTap: () => goTo(context, const SettingsScreen())),
      KButton('QUIT', width: 300, color: KJ.maroon, icon: Icons.power_settings_new, onTap: () {
        Save.I.flush();
        SystemNavigator.pop();
        if (Platform.isWindows) exit(0);
      }),
    ];

    return Scaffold(
      backgroundColor: KJ.black,
      body: KBackdrop(
        child: SafeArea(
          child: LayoutBuilder(builder: (BuildContext ctx, BoxConstraints bc) {
            final bool wide = bc.maxWidth > 900;
            if (wide) {
              return Row(children: [
                Expanded(child: Center(child: logo)),
                SizedBox(
                  width: 360,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        for (final Widget b in buttons) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: b),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 30),
              ]);
            }
            return SingleChildScrollView(
              child: Column(children: [
                const SizedBox(height: 16),
                logo,
                const SizedBox(height: 16),
                for (final Widget b in buttons) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: b),
                const SizedBox(height: 16),
              ]),
            );
          }),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name = TextEditingController(text: Save.I.name);
  late final TextEditingController _server = TextEditingController(text: Save.I.server);

  @override
  void dispose() {
    Save.I.name = _name.text.trim().isEmpty ? 'Operator' : _name.text.trim();
    Save.I.server = _server.text.trim();
    Save.I.flush();
    _name.dispose();
    _server.dispose();
    super.dispose();
  }

  InputDecoration _dec(String l) => InputDecoration(
        labelText: l,
        labelStyle: KJ.t(13, color: KJ.lime),
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: KJ.gold, width: 2)),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: KJ.lime, width: 2)),
      );

  @override
  Widget build(BuildContext context) {
    return KScaffold(
      title: 'SETTINGS',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: KPanel(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('MUSIC VOLUME', style: KJ.t(14, color: KJ.lime)),
                Slider(
                  value: Save.I.musicVol,
                  activeColor: KJ.gold,
                  inactiveColor: KJ.maroon,
                  onChanged: (double v) {
                    setState(() => Save.I.musicVol = v);
                    Audio.I.applyVolumes();
                  },
                ),
                Text('SOUND EFFECTS VOLUME', style: KJ.t(14, color: KJ.lime)),
                Slider(
                  value: Save.I.sfxVol,
                  activeColor: KJ.gold,
                  inactiveColor: KJ.maroon,
                  onChanged: (double v) => setState(() => Save.I.sfxVol = v),
                  onChangeEnd: (double v) => Audio.I.sfx('confirm'),
                ),
                const SizedBox(height: 8),
                TextField(controller: _name, style: KJ.t(15), decoration: _dec('PLAYER NAME'), maxLength: 14),
                const SizedBox(height: 8),
                TextField(controller: _server, style: KJ.t(15), decoration: _dec('ONLINE RELAY SERVER (ws://host:port)')),
                const SizedBox(height: 14),
                Text('Kikai Jugeki  -  a Korean-themed robot shooter.\nAll music and sounds are synthesized in the game.', style: KJ.t(11, color: KJ.gold, w: FontWeight.w500)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
