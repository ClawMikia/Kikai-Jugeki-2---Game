class MapDef {
  final int index;
  final String region, name, blurb;
  final int stages, theme;
  final double nx, ny;
  const MapDef(this.index, this.region, this.name, this.nx, this.ny, this.stages, this.theme, this.blurb);
}

const List<int> kStageCycle = [20, 45, 50, 75];

const List<List<Object>> _raw = [
  ['Seoul', 'Gangnam Grid', 0.38, 0.27],
  ['Seoul', 'Hongdae Underground', 0.33, 0.24],
  ['Seoul', 'Myeongdong Neon Maze', 0.36, 0.22],
  ['Seoul', 'Gyeongbokgung Vault', 0.35, 0.19],
  ['Seoul', 'Namsan Tower Siege', 0.39, 0.23],
  ['Seoul', 'Han River Pumps', 0.34, 0.28],
  ['Incheon', 'Airport Cargo Bay', 0.26, 0.26],
  ['Incheon', 'Harbor Cranes', 0.28, 0.31],
  ['Suwon', 'Hwaseong Fortress', 0.36, 0.34],
  ['Paju', 'DMZ Outpost', 0.34, 0.10],
  ['Cheorwon', 'Frozen Plain', 0.45, 0.10],
  ['Chuncheon', 'Lake Foundry', 0.50, 0.19],
  ['Gangneung', 'Coastal Bunkers', 0.68, 0.20],
  ['Sokcho', 'Fishing Port', 0.66, 0.11],
  ['Seorak', 'Mountain Pass', 0.60, 0.15],
  ['Pyeongchang', 'Ski Complex', 0.60, 0.23],
  ['Wonju', 'Mission Base', 0.50, 0.28],
  ['Daejeon', 'Research Campus', 0.40, 0.45],
  ['Sejong', 'Government Block', 0.38, 0.40],
  ['Cheongju', 'Chip Fab', 0.44, 0.38],
  ['Jeonju', 'Hanok Village', 0.33, 0.55],
  ['Gunsan', 'Shipyard', 0.26, 0.50],
  ['Mokpo', 'Salt Docks', 0.24, 0.74],
  ['Gwangju', 'Optics Valley', 0.30, 0.68],
  ['Suncheon', 'Reed Marsh Station', 0.40, 0.76],
  ['Yeosu', 'Oil Refinery', 0.46, 0.80],
  ['Namhae', 'Island Garrison', 0.52, 0.83],
  ['Jinju', 'Fortress Ruins', 0.52, 0.72],
  ['Changwon', 'Machine Works', 0.62, 0.76],
  ['Ulsan', 'Shipbuilding Yard', 0.76, 0.69],
  ['Busan', 'Gamcheon Heights', 0.70, 0.80],
  ['Busan', 'Haeundae Towers', 0.74, 0.76],
  ['Busan', 'Gwangan Bridge', 0.67, 0.77],
  ['Busan', 'Jagalchi Market', 0.65, 0.83],
  ['Busan', 'Container Terminal', 0.63, 0.80],
  ['Daegu', 'Textile Mills', 0.64, 0.62],
  ['Daegu', 'Apsan Radar', 0.68, 0.58],
  ['Pohang', 'Steel Mill', 0.80, 0.60],
  ['Gyeongju', 'Tomb Mounds', 0.74, 0.65],
  ['Andong', 'Mask Village', 0.64, 0.48],
  ['Jecheon', 'Cave Complex', 0.54, 0.40],
  ['Chungju', 'Dam Control', 0.50, 0.34],
  ['Ulleungdo', 'Volcano Island', 0.94, 0.34],
  ['Dokdo', 'Rock Fortress', 0.96, 0.46],
  ['Jeju', 'Lava Tubes', 0.17, 0.93],
  ['Jeju', 'Hallasan Crater', 0.24, 0.95],
  ['Jeju', 'Seongsan Peak', 0.31, 0.93],
  ['Baekdu', 'Heaven Lake', 0.50, 0.05],
  ['Baekdu', 'Cheonji Core Reactor', 0.57, 0.08],
  ['Final', 'The Mother Foundry', 0.45, 0.52],
];

const List<String> _story = [
  'Rogue patrol units have sealed the district. Infiltrate quietly and cut their command chain.',
  'A gang of rebel bots controls the power grid here. Shut them down before they notice you.',
  'The old city is crawling with armed sentries. Fuel lines are rumored to run beneath the streets.',
  'Intel says a reactor relay hides in this sector. Reach the extraction gate alive.',
  'Corrupted police units are hunting every unit that moves. Stay in the shadows.',
  'Heavy gunners guard the passage ahead. Traps have been laid along every corridor.',
  'A signal from the Mother Foundry echoes through this place. Follow it, destroy it.',
  'Snipers cover every sightline. Move low, strike from behind, leave nothing running.',
  'The enemy has fortified the area with sentry turrets and press machines. Use the terrain.',
  'This was once a peaceful place. Now only the hum of hostile machines remains.',
];

class Maps {
  static final List<MapDef> all = List<MapDef>.generate(_raw.length, (int i) {
    final List<Object> r = _raw[i];
    return MapDef(i, r[0] as String, r[1] as String, (r[2] as num).toDouble(), (r[3] as num).toDouble(),
        kStageCycle[i % 4], i % 6, _story[i % _story.length]);
  });
  static List<int> get stageCounts => all.map((MapDef m) => m.stages).toList();
  static int get totalStages => all.fold(0, (int a, MapDef m) => a + m.stages);

  /// Rough outline of the southern peninsula, normalized 0..1.
  static const List<List<double>> outline = [
    [0.30, 0.04], [0.45, 0.04], [0.58, 0.06], [0.70, 0.12], [0.74, 0.22], [0.80, 0.34],
    [0.84, 0.46], [0.86, 0.58], [0.82, 0.66], [0.78, 0.74], [0.70, 0.84], [0.58, 0.88],
    [0.48, 0.87], [0.38, 0.84], [0.28, 0.80], [0.20, 0.72], [0.22, 0.62], [0.20, 0.52],
    [0.24, 0.42], [0.26, 0.34], [0.24, 0.26], [0.28, 0.16], [0.28, 0.08],
  ];
}
