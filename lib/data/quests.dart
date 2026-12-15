import '../core/save.dart';

const List<String> kPeriodNames = ['Daily', 'Weekly', 'Monthly', 'Yearly'];

class QKind {
  final String id, text;
  final int base;
  const QKind(this.id, this.text, this.base);
}

const List<QKind> _kinds = [
  QKind('kills', 'Eliminate {n} robots', 20),
  QKind('stealth', 'Perform {n} stealth kills', 5),
  QKind('brutal', 'Perform {n} brutal fatalities', 3),
  QKind('trapkills', 'Kill {n} robots with traps', 3),
  QKind('melee', 'Get {n} melee kills', 6),
  QKind('thrown', 'Kill {n} robots with throwables', 4),
  QKind('shots', 'Fire {n} shots', 150),
  QKind('stages', 'Clear {n} campaign stages', 2),
  QKind('waves', 'Survive {n} endless waves', 5),
  QKind('credits', 'Earn {n} credits', 800),
  QKind('coop', 'Finish {n} co-op matches', 1),
  QKind('ability', 'Use abilities {n} times', 8),
  QKind('gadget', 'Deploy gadgets {n} times', 6),
  QKind('throw', 'Throw {n} grenades', 8),
  QKind('reload', 'Reload {n} times', 20),
  QKind('buy', 'Buy {n} workshop items', 2),
  QKind('levelup', 'Gain {n} levels', 1),
  QKind('boss', 'Defeat {n} bosses', 1),
  QKind('ghost', 'Clear {n} stages undetected', 1),
  QKind('explosive', 'Kill {n} robots with explosions', 5),
  QKind('heal', 'Pick up {n} repair kits', 3),
  QKind('cores', 'Destroy {n} reactor cores', 2),
  QKind('dash', 'Dash {n} times', 10),
  QKind('minutes', 'Play {n} minutes', 10),
];

class Quest {
  final int id, period, target, credits, xp;
  final String kind, title;
  const Quest(this.id, this.period, this.kind, this.title, this.target, this.credits, this.xp);
  String get key => '$period:$id';
}

class Quests {
  static const List<int> counts = [30, 100, 300, 100];
  static const List<double> mult = [1, 6, 22, 160];
  static final List<List<Quest>> byPeriod = _build();
  static final Map<String, List<Quest>> byKind = _index();

  static List<List<Quest>> _build() {
    final List<List<Quest>> out = [];
    for (int p = 0; p < 4; p++) {
      final List<Quest> l = [];
      for (int i = 0; i < counts[p]; i++) {
        final QKind k = _kinds[i % _kinds.length];
        final int tier = i ~/ _kinds.length; // 0,1,2...
        final double scale = mult[p] * (1 + tier * 0.6);
        int target = (k.base * scale).round();
        if (k.id == 'ghost' || k.id == 'boss' || k.id == 'levelup' || k.id == 'coop') {
          target = (k.base * (1 + p * 1.5 + tier)).round();
        }
        if (target < 1) target = 1;
        final String num = target.toString();
        final String title = '${kPeriodNames[p]} #${(i + 1).toString().padLeft(3, '0')}: ${k.text.replaceAll('{n}', num)}';
        final int credits = (120 * (1 + p * 2.5) * (1 + tier * 0.35) * (1 + (i % 5) * 0.1)).round();
        final int xp = (40 * (1 + p * 2.2) * (1 + tier * 0.3)).round();
        l.add(Quest(i, p, k.id, title, target, credits, xp));
      }
      out.add(l);
    }
    return out;
  }

  static Map<String, List<Quest>> _index() {
    final Map<String, List<Quest>> m = {};
    for (final List<Quest> l in byPeriod) {
      for (final Quest q in l) {
        m.putIfAbsent(q.kind, () => []).add(q);
      }
    }
    return m;
  }

  static int periodKey(int p, [DateTime? now]) {
    final DateTime d = now ?? DateTime.now();
    switch (p) {
      case 0:
        return d.year * 10000 + d.month * 100 + d.day;
      case 1:
        return DateTime(d.year, d.month, d.day).difference(DateTime(2024, 1, 1)).inDays ~/ 7;
      case 2:
        return d.year * 100 + d.month;
      default:
        return d.year;
    }
  }

  static String _pk(Quest q) => '${q.period}:${periodKey(q.period)}:${q.id}';

  static int progress(Quest q) => (Save.I.qp[_pk(q)] as int?) ?? 0;
  static bool claimed(Quest q) => Save.I.qc.contains(_pk(q));
  static bool done(Quest q) => progress(q) >= q.target;

  /// Report a gameplay event; adds to every matching quest of the current periods.
  static void report(String kind, [int n = 1]) {
    final List<Quest>? l = byKind[kind];
    if (l == null) return;
    for (final Quest q in l) {
      final String k = _pk(q);
      final int cur = (Save.I.qp[k] as int?) ?? 0;
      if (cur >= q.target) continue;
      Save.I.qp[k] = cur + n;
    }
    Save.I.touch();
  }

  /// Returns true if reward was granted.
  static bool claim(Quest q) {
    if (!done(q) || claimed(q)) return false;
    Save.I.qc.add(_pk(q));
    Save.I.credits = Save.I.credits + q.credits;
    Save.I.addXp(q.xp);
    return true;
  }

  /// Drop progress/claims belonging to expired periods.
  static void cleanup() {
    final Set<String> valid = {};
    for (int p = 0; p < 4; p++) {
      valid.add('$p:${periodKey(p)}:');
    }
    Save.I.qp.removeWhere((String k, dynamic v) => !valid.any((String pre) => k.startsWith(pre)));
    Save.I.qc.removeWhere((dynamic k) => !valid.any((String pre) => (k as String).startsWith(pre)));
    Save.I.touch();
  }
}
