import 'package:flutter/material.dart';
import '../core/palette.dart';
import '../core/save.dart';

class WTab {
  final int id;
  final String name, single, stat;
  final double max;
  const WTab(this.id, this.name, this.single, this.stat, this.max);
}

const List<WTab> kTabs = [
  WTab(0, 'Chassis Frames', 'Frame', 'hp', 0.40),
  WTab(1, 'Armor Plating', 'Plate', 'armor', 0.30),
  WTab(2, 'Optical Heads', 'Optic', 'acc', 0.30),
  WTab(3, 'Barrel Mods', 'Barrel', 'dmg', 0.35),
  WTab(4, 'Magazine Cells', 'Magazine', 'ammo', 0.50),
  WTab(5, 'Power Cores', 'Core', 'cd', 0.30),
  WTab(6, 'Servo Joints', 'Servo', 'speed', 0.25),
  WTab(7, 'Camo Paints', 'Paint', 'stealth', 0.30),
  WTab(8, 'Decal Sets', 'Decal', 'xp', 0.20),
  WTab(9, 'Exhaust Trails', 'Trail', 'credits', 0.20),
  // 10 new categories
  WTab(10, 'Cooling Systems', 'Cooler', 'rof', 0.25),
  WTab(11, 'Firmware Chips', 'Chip', 'crit', 0.25),
  WTab(12, 'Ammo Alloys', 'Alloy', 'dmg', 0.20),
  WTab(13, 'Grips and Stocks', 'Grip', 'reload', 0.30),
  WTab(14, 'Regen Cells', 'Cell', 'regen', 0.40),
  WTab(15, 'Sensor Arrays', 'Sensor', 'view', 0.25),
  WTab(16, 'Noise Dampeners', 'Dampener', 'quiet', 0.35),
  WTab(17, 'Victory Banners', 'Banner', 'luck', 0.30),
  WTab(18, 'Kill-Cam Effects', 'Effect', 'xp', 0.20),
  WTab(19, 'Aura Emitters', 'Aura', 'luck', 0.20),
];

const Map<String, String> kStatLabel = {
  'hp': 'Max HP', 'armor': 'Damage reduction', 'acc': 'Accuracy', 'dmg': 'Damage',
  'ammo': 'Ammo capacity', 'cd': 'Cooldown reduction', 'speed': 'Move speed',
  'stealth': 'Stealth', 'xp': 'XP gain', 'credits': 'Credit gain', 'rof': 'Fire rate',
  'crit': 'Crit chance', 'reload': 'Reload speed', 'regen': 'Regeneration',
  'view': 'Sensor range', 'quiet': 'Noise reduction', 'luck': 'Pickup luck',
};

const List<String> _prefix = [
  'Hanok', 'Taegeuk', 'Dokkaebi', 'Hwarang', 'Cheonma', 'Baekho', 'Cheongryong', 'Jujak',
  'Hyeonmu', 'Gaya', 'Silla', 'Goryeo', 'Joseon', 'Gyeongbok', 'Namsan', 'Hallasan',
  'Baekdu', 'Seorak', 'Jirisan', 'Dokdo', 'Arirang', 'Pungmul', 'Samul', 'Dancheong',
  'Mugunghwa', 'Haetae', 'Geobuk', 'Hangang', 'Insa', 'Bulguk',
];
const List<String> _series = [
  'Hana', 'Dul', 'Set', 'Net', 'Daseot', 'Yeoseot', 'Ilgop', 'Yeodeol', 'Ahop', 'Yeol',
  'Il', 'I', 'Sam', 'Sa', 'O', 'Yuk', 'Chil', 'Pal', 'Gu', 'Sip',
];
const List<String> kRarity = ['Common', 'Uncommon', 'Rare', 'Epic', 'Legendary'];

class WItem {
  final int tab, idx, rarity, price, tint;
  final String name;
  final double bonus;
  const WItem(this.tab, this.idx, this.name, this.rarity, this.price, this.bonus, this.tint);

  WTab get t => kTabs[tab];
  Color get color => <Color>[KJ.lime, KJ.gold, KJ.maroon][tint];
  Color get rarityColor {
    switch (rarity) {
      case 0:
        return KJ.dark(KJ.lime, 0.5);
      case 1:
        return KJ.lime;
      case 2:
        return KJ.dark(KJ.gold, 0.25);
      case 3:
        return KJ.gold;
      default:
        return KJ.mix(KJ.gold, KJ.maroon, 0.4);
    }
  }
}

class Workshop {
  static const int perTab = 600;

  static WItem itemAt(int tab, int idx) {
    final int p = idx % 30;
    final int s = idx ~/ 30;
    final int rarity = idx < 240 ? 0 : idx < 420 ? 1 : idx < 540 ? 2 : idx < 588 ? 3 : 4;
    final int price = idx == 0 ? 0 : (60 + idx * 15 + (idx * idx) ~/ 18) * (1 + tab % 5 ~/ 2);
    final double bonus = kTabs[tab].max * (idx + 1) / perTab;
    return WItem(tab, idx, '${_prefix[p]} ${_series[s]} ${kTabs[tab].single}', rarity, price, bonus, (p + s) % 3);
  }

  /// Sum of equipped workshop bonuses by stat key.
  static Map<String, double> bonuses() {
    final Map<String, double> m = {};
    final List<int> eq = Save.I.eq;
    for (int t = 0; t < kTabs.length; t++) {
      final WItem it = itemAt(t, eq[t]);
      m[it.t.stat] = (m[it.t.stat] ?? 0) + it.bonus;
    }
    return m;
  }
}
