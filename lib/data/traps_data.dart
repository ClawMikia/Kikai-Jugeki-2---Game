/// Trap archetypes:
/// 0 spikes, 1 laser, 2 mine, 3 flame, 4 electric, 5 gas, 6 saw, 7 turret,
/// 8 crusher, 9 oil, 10 magnet, 11 alarm, 12 beartrap, 13 stun pulse, 14 conveyor
class TrapDef {
  final int id, arch;
  final String name;
  final double dmg, period, on, radius;
  final bool alarm;
  final int tint; // 0 lime, 1 gold, 2 maroon
  const TrapDef(this.id, this.arch, this.name, this.dmg, this.period, this.on, this.radius, this.tint,
      {this.alarm = false});
}

const List<TrapDef> kTraps = [
  TrapDef(0, 0, 'Dokkaebi Spike Bed', 28, 2.4, 0.9, 34, 2),
  TrapDef(1, 0, 'Gold Needle Array', 44, 3.2, 0.6, 38, 1),
  TrapDef(2, 1, 'Crimson Tripwire', 12, 0.0, 0.0, 0, 2, alarm: true),
  TrapDef(3, 1, 'Lime Cutter Grid', 38, 3.0, 1.6, 0, 0),
  TrapDef(4, 2, 'Haetae Proximity Mine', 95, 0, 0, 110, 2),
  TrapDef(5, 2, 'Cluster Landmine', 60, 0, 0, 165, 1),
  TrapDef(6, 3, 'Dragon Breath Jet', 22, 4.0, 1.6, 150, 2),
  TrapDef(7, 3, 'Gas Torch Gate', 30, 3.2, 1.2, 120, 1),
  TrapDef(8, 4, 'Arc Floor Plate', 24, 3.0, 1.2, 52, 0),
  TrapDef(9, 4, 'Thunder Grid', 34, 4.0, 1.0, 64, 1),
  TrapDef(10, 5, 'Green Fog Vent', 11, 0, 0, 120, 0),
  TrapDef(11, 5, 'Corrosive Mist', 20, 0, 0, 100, 2),
  TrapDef(12, 6, 'Rotating Saw Rail', 60, 3.2, 0, 26, 2),
  TrapDef(13, 6, 'Orbiting Buzzsaw', 55, 4.0, 0, 26, 1),
  TrapDef(14, 7, 'Wall Gatling Nest', 7, 0.11, 0, 520, 2),
  TrapDef(15, 7, 'Sentry Eye Cannon', 34, 1.6, 0, 600, 1),
  TrapDef(16, 8, 'Hydraulic Press', 140, 3.6, 0, 46, 1),
  TrapDef(17, 8, 'Ceiling Slammer', 180, 5.0, 0, 52, 2),
  TrapDef(18, 9, 'Slick Oil Pool', 0, 0, 0, 62, 2),
  TrapDef(19, 9, 'Fuel Spill', 0, 0, 0, 74, 1),
  TrapDef(20, 10, 'Gaya Magnet Core', 14, 0, 0, 170, 0),
  TrapDef(21, 10, 'Repel Coil', 0, 0, 0, 150, 1),
  TrapDef(22, 11, 'Pressure Alarm Plate', 0, 10, 0, 30, 1, alarm: true),
  TrapDef(23, 11, 'Siren Pole', 0, 8, 0, 36, 2, alarm: true),
  TrapDef(24, 12, 'Iron Jaw Trap', 32, 8, 2.0, 22, 1),
  TrapDef(25, 12, 'Net Launcher Plate', 5, 9, 3.0, 26, 0),
  TrapDef(26, 13, 'EMP Pulse Tower', 6, 5.0, 1.5, 160, 0),
  TrapDef(27, 13, 'Static Burst Node', 10, 4.0, 1.2, 130, 1),
  TrapDef(28, 14, 'Conveyor Belt', 0, 0, 0, 60, 2),
  TrapDef(29, 14, 'Rotor Belt', 0, 0, 0, 70, 0),
];
