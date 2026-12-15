import 'package:flutter/material.dart';
import 'core/audio.dart';
import 'core/palette.dart';
import 'core/save.dart';
import 'data/quests.dart';
import 'screens/title_screen.dart';
import 'ui/kj_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Save.I.load();
  Quests.cleanup();
  runApp(const KikaiApp());
  // audio is synthesized after the first frame so the window opens immediately
  Audio.I.init().then((_) => Audio.I.music('menu'));
}

class KikaiApp extends StatelessWidget {
  const KikaiApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kTitle,
      debugShowCheckedModeBanner: false,
      theme: KJ.theme(),
      home: const TitleScreen(),
    );
  }
}
