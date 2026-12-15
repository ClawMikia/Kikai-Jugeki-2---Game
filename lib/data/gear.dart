/// Gear kinds: 0 gadget, 1 melee, 2 ranged, 3 throwable, 4 ability. 40 each.
const List<String> kGearKinds = ['Gadgets', 'Melee Weapons', 'Ranged Weapons', 'Throwables', 'Abilities'];

const List<String> _codes = [
  'Hwarang', 'Sinseon', 'Gwanggaeto', 'Eulji', 'Jangbogo', 'Seondeok', 'Gyeonu', 'Jiknyeo',
  'Baekje', 'Goguryeo', 'Silla', 'Gaya', 'Balhae', 'Tamna', 'Dokkaebi', 'Gumiho', 'Haetae',
  'Bulgasari', 'Cheoyong', 'Jeoseung', 'Samjoko', 'Bonghwang', 'Gihwa', 'Cheonma', 'Yongma',
  'Hanbat', 'Seorak', 'Taebaek', 'Mudeung', 'Palgong', 'Odae', 'Chilbo', 'Naksan', 'Muryeong',
  'Dangun', 'Hongbeom', 'Jumong', 'Onjo', 'Geumgwan', 'Haemosu', 'Yeongsan', 'Sosan',
  'Hwangsan', 'Cheongsan', 'Bukak', 'Inwang', 'Gwanak', 'Bulguk', 'Mireuk', 'Sanshin',
];

class Gear {
  final int id, kind, arch, tier, price, reqLevel;
  final String name, desc;
  final Map<String, double> p;
  const Gear(this.id, this.kind, this.arch, this.tier, this.name, this.price, this.reqLevel, this.p, this.desc);
  int get idx => id % 40;
}

// ---- Ranged archetypes ----
// name, dmg, rof, spread, speed, mag, reload, pellets, noise, pierce, expl, life, snd
const List<List<Object>> _ranged = [
  ['Pistol', 18.0, 4.5, 0.03, 950.0, 12.0, 1.1, 1.0, 520.0, 0.0, 0.0, 1.0, 0.0],
  ['SMG', 10.0, 13.0, 0.09, 900.0, 32.0, 1.4, 1.0, 600.0, 0.0, 0.0, 0.9, 1.0],
  ['Assault Rifle', 17.0, 8.5, 0.05, 1000.0, 30.0, 1.8, 1.0, 700.0, 0.0, 0.0, 1.2, 2.0],
  ['Shotgun', 9.0, 1.3, 0.22, 800.0, 6.0, 2.2, 8.0, 800.0, 0.0, 0.0, 0.45, 3.0],
  ['Sniper Rifle', 95.0, 0.8, 0.004, 2400.0, 5.0, 2.4, 1.0, 900.0, 1.0, 0.0, 1.5, 4.0],
  ['Light MG', 14.0, 11.0, 0.10, 950.0, 100.0, 3.2, 1.0, 750.0, 0.0, 0.0, 1.1, 5.0],
  ['Revolver', 48.0, 2.2, 0.02, 1100.0, 6.0, 2.0, 1.0, 650.0, 0.0, 0.0, 1.2, 6.0],
  ['Rocket Launcher', 55.0, 0.8, 0.01, 600.0, 4.0, 2.6, 1.0, 800.0, 0.0, 110.0, 2.0, 7.0],
  ['Railgun', 75.0, 1.1, 0.0, 3200.0, 8.0, 2.2, 1.0, 380.0, 4.0, 0.0, 1.2, 8.0],
  ['Flamethrower', 5.0, 28.0, 0.25, 420.0, 120.0, 2.8, 1.0, 380.0, 99.0, 0.0, 0.38, 9.0],
];

// ---- Melee archetypes ---- name, dmg, range, cd, stun, knock
const List<List<Object>> _melee = [
  ['Combat Knife', 40.0, 44.0, 0.35, 0.0, 0.0],
  ['Stun Baton', 30.0, 52.0, 0.45, 1.5, 0.0],
  ['Katana', 60.0, 62.0, 0.5, 0.0, 0.0],
  ['Battle Axe', 85.0, 54.0, 0.8, 0.0, 40.0],
  ['Spear', 55.0, 78.0, 0.6, 0.0, 20.0],
  ['Chain Whip', 35.0, 90.0, 0.4, 0.0, 0.0],
  ['War Hammer', 120.0, 56.0, 1.1, 0.8, 80.0],
  ['Claw Blades', 28.0, 40.0, 0.2, 0.0, 0.0],
];

// ---- Throwable archetypes ---- name, dmg, radius, duration
const List<List<Object>> _throw = [
  ['Frag Grenade', 80.0, 120.0, 0.0],
  ['Smoke Canister', 0.0, 140.0, 10.0],
  ['Flashbang', 0.0, 190.0, 3.0],
  ['EMP Grenade', 20.0, 210.0, 4.0],
  ['Fire Bomb', 14.0, 110.0, 6.0],
  ['Sticky Charge', 140.0, 140.0, 1.5],
  ['Noise Maker', 0.0, 500.0, 6.0],
  ['Cluster Bomb', 40.0, 90.0, 0.0],
];

const List<String> _gadgets = [
  'Decoy Drone', 'Radar Pulse', 'Mine Layer', 'Auto Turret', 'Hack Pulse',
  'Grapple Lunge', 'Signal Jammer', 'Nano Patch', 'Arc Wire', 'Ammo Crate',
];
const List<String> _gadgetDesc = [
  'Deploys a decoy that draws enemy attention.',
  'Reveals all enemies for a few seconds.',
  'Plants a proximity mine under you.',
  'Deploys a turret that shoots enemies.',
  'Disables nearby traps and turrets.',
  'Lunges forward through the aim direction.',
  'Slows enemy detection around you.',
  'Repairs a chunk of HP.',
  'Lays a wire that stuns enemies crossing it.',
  'Refills reserve ammo.',
];
const List<String> _abilities = [
  'Dash', 'Overclock', 'Barrier', 'Cloak', 'Shockwave',
  'Self Repair', 'Berserk', 'Magnet', 'Sonic Lure', 'Phase Shift',
];
const List<String> _abilityDesc = [
  'Burst forward, invulnerable while dashing.',
  'Faster fire rate and movement.',
  'Absorbs most incoming damage.',
  'Become nearly invisible to enemies.',
  'Stuns and pushes enemies around you.',
  'Heal over a few seconds.',
  'Big damage boost, take more damage.',
  'Pulls in every pickup nearby.',
  'Makes noise far away to lure enemies.',
  'Pass through bullets and traps briefly.',
];

class GearDb {
  static final List<Gear> all = _build();
  static Gear byId(int id) => all[id];
  static List<Gear> ofKind(int kind) => all.sublist(kind * 40, kind * 40 + 40);

  static List<Gear> _build() {
    final List<Gear> out = [];
    // kind 0 gadgets: 10 archetypes x 4 tiers
    for (int i = 0; i < 40; i++) {
      final int arch = i ~/ 4, tier = i % 4;
      out.add(Gear(i, 0, arch, tier, '${_codes[(i + 3) % _codes.length]} ${_gadgets[arch]}',
          150 * (tier + 1) * (tier + 1) + arch * 40, tier * 8 + arch ~/ 2 + 1,
          {'power': 1.0 + tier * 0.4, 'cd': 18.0 - tier * 2.5}, _gadgetDesc[arch]));
    }
    // kind 1 melee: 8 archetypes x 5 tiers
    for (int i = 0; i < 40; i++) {
      final int arch = i ~/ 5, tier = i % 5;
      final List<Object> a = _melee[arch];
      final double m = 1 + tier * 0.3;
      out.add(Gear(40 + i, 1, arch, tier, '${_codes[(i + 11) % _codes.length]} ${a[0]}',
          120 * (tier + 1) * (tier + 1) + arch * 30, tier * 7 + arch + 1,
          {'dmg': (a[1] as double) * m, 'range': a[2] as double, 'cd': (a[3] as double) * (1 - tier * 0.05),
           'stun': a[4] as double, 'knock': a[5] as double},
          'Melee. Silent takedowns on unaware enemies.'));
    }
    // kind 2 ranged: 10 archetypes x 4 tiers
    for (int i = 0; i < 40; i++) {
      final int arch = i ~/ 4, tier = i % 4;
      final List<Object> a = _ranged[arch];
      out.add(Gear(80 + i, 2, arch, tier, '${_codes[(i + 7) % _codes.length]} ${a[0]}',
          200 * (tier + 1) * (tier + 1) + arch * 60, tier * 8 + arch + 1,
          {
            'dmg': (a[1] as double) * (1 + tier * 0.35),
            'rof': (a[2] as double) * (1 + tier * 0.08),
            'spread': (a[3] as double) * (1 - tier * 0.1),
            'speed': a[4] as double,
            'mag': ((a[5] as double) * (1 + tier * 0.2)).roundToDouble(),
            'reload': a[6] as double,
            'pellets': a[7] as double,
            'noise': (a[8] as double) * (1 - tier * 0.07),
            'pierce': a[9] as double,
            'expl': a[10] as double,
            'life': a[11] as double,
            'snd': a[12] as double,
          },
          'Ranged weapon.'));
    }
    // kind 3 throwables: 8 archetypes x 5 tiers
    for (int i = 0; i < 40; i++) {
      final int arch = i ~/ 5, tier = i % 5;
      final List<Object> a = _throw[arch];
      final double m = 1 + tier * 0.25;
      out.add(Gear(120 + i, 3, arch, tier, '${_codes[(i + 19) % _codes.length]} ${a[0]}',
          90 * (tier + 1) * (tier + 1) + arch * 25, tier * 7 + arch + 1,
          {'dmg': (a[1] as double) * m, 'radius': (a[2] as double) * (1 + tier * 0.08),
           'dur': (a[3] as double) * (1 + tier * 0.1), 'count': 3.0 + tier},
          'Throwable.'));
    }
    // kind 4 abilities: 10 archetypes x 4 tiers
    for (int i = 0; i < 40; i++) {
      final int arch = i ~/ 4, tier = i % 4;
      out.add(Gear(160 + i, 4, arch, tier, '${_codes[(i + 27) % _codes.length]} ${_abilities[arch]}',
          250 * (tier + 1) * (tier + 1) + arch * 50, tier * 8 + arch ~/ 2 + 2,
          {'power': 1.0 + tier * 0.35, 'cd': 16.0 - tier * 2.0}, _abilityDesc[arch]));
    }
    return out;
  }
}
