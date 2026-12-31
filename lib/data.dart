import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fasting.dart';
import 'diet.dart';
import 'food.dart';
import 'needs.dart';
import 'next.dart';
import 'plates.dart';
import 'report.dart';
import 'round.dart';
import 'ryp.dart';
import 'trip.dart';

/// Hvordan en øvelse måles.
enum Kind { vekt, kropp, tid }

class Exercise {
  final String id, name, muscle;
  final Kind kind;
  const Exercise(this.id, this.name, this.muscle, [this.kind = Kind.vekt]);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'muscle': muscle, 'kind': kind.name};
  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(j['id'],
      j['name'], j['muscle'], Kind.values.byName(j['kind'] as String));

  String get unit => kind == Kind.tid ? 'sek' : 'reps';
}

class ProgramItem {
  String exId;
  int sets, reps, rest;

  /// Øvelsen i RYP-tabellen denne følger settene til. Tom for valgfrie
  /// øvelser med eget antall sett, og null utenfor RYP.
  String? slot;
  ProgramItem(this.exId, this.sets, this.reps, this.rest, [this.slot]);
  ProgramItem copy() => ProgramItem(exId, sets, reps, rest, slot);

  bool get _weighted => store.ex(exId).kind == Kind.vekt;
  RypRow? _row(Ryp r) => r.row(exId, store.ex(exId).muscle, slot);
  int rypSets(Ryp r, int session) => !_weighted || slot == ''
      ? sets
      : _row(r)?.sets[r.phase(session)] ?? 2;

  /// Om øvelsen avsluttes med droppsett.
  bool rypDrop(Ryp r, int session) =>
      _weighted && r.phase(session) == 2 && (_row(r)?.drop ?? false);
  bool rypWarm(Ryp r) => _weighted && (_row(r)?.warm ?? false);

  /// Bytter øvelse, men beholder plassen i RYP-tabellen.
  void swap(Exercise e, Ryp r) {
    slot ??= _row(r)?.exId;
    exId = e.id;
    if (e.kind != Kind.vekt) {
      sets = 2;
      reps = e.kind == Kind.tid ? 30 : 15;
    }
  }

  Map<String, dynamic> toJson() =>
      {'ex': exId, 'sets': sets, 'reps': reps, 'rest': rest, 'slot': ?slot};
  factory ProgramItem.fromJson(Map<String, dynamic> j) =>
      ProgramItem(j['ex'], j['sets'], j['reps'], j['rest'], j['slot']);
}

/// Øvelsene slik de står i RYP-heftet.
List<ProgramItem> rypItems(Ryp r) => [
      for (final x in r.rows)
        ProgramItem(x.exId, x.sets.first, r.reps(0), r.rest, x.exId),
      if (!r.sport) ProgramItem('situps', 2, 15, r.rest, ''),
    ];

/// En valgfri øvelse ved siden av dem i heftet.
ProgramItem rypExtra(Exercise e, Ryp r) => ProgramItem(
    e.id,
    2,
    switch (e.kind) { Kind.vekt => r.reps(0), Kind.kropp => 15, Kind.tid => 30 },
    r.rest,
    '');

class Program {
  String id, name;
  List<ProgramItem> items;
  Program(this.id, this.name, this.items);
  Program copy() => Program(id, name, [for (final i in items) i.copy()]);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'items': items};
  factory Program.fromJson(Map<String, dynamic> j) => Program(j['id'],
      j['name'], [for (final i in j['items']) ProgramItem.fromJson(i)]);
}

class SetLog {
  double? kg;
  int? reps; // sekunder for tidsøvelser
  bool done;

  /// Droppsett: lettere vekt rett etter siste sett.
  final bool drop;
  SetLog({this.kg, this.reps, this.done = false, this.drop = false});
  Map<String, dynamic> toJson() =>
      {'kg': kg, 'reps': reps, 'done': done, if (drop) 'drop': true};
  factory SetLog.fromJson(Map<String, dynamic> j) => SetLog(
      kg: (j['kg'] as num?)?.toDouble(), reps: j['reps'], done: j['done'], drop: j['drop'] ?? false);

  /// Estimert 1RM (Epley).
  double get e1rm {
    final k = kg ?? 0, r = reps ?? 0;
    if (r <= 0) return 0;
    return r == 1 ? k : k * (1 + r / 30);
  }
}

class WorkoutEx {
  /// Vekten brukeren satte programmet ned til i denne økta.
  double? lowered;
  final String exId;
  final int target, rest;
  final List<SetLog> sets;

  /// Oppvarmingssett. De krysses av i økta, men lagres ikke i historikken.
  List<SetLog> warmup;
  WorkoutEx(this.exId, this.target, this.rest, this.sets,
      {this.lowered, this.warmup = const []});
  Map<String, dynamic> toJson() =>
      {'lowered': ?lowered, 'ex': exId, 'target': target, 'rest': rest, 'sets': sets,
        if (warmup.isNotEmpty) 'warmup': warmup};
  factory WorkoutEx.fromJson(Map<String, dynamic> j) => WorkoutEx(j['ex'],
      j['target'], j['rest'], [for (final s in j['sets']) SetLog.fromJson(s)],
      lowered: (j['lowered'] as num?)?.toDouble(),
      warmup: [for (final s in j['warmup'] ?? const []) SetLog.fromJson(s)]);
}

class Workout {
  final String name;
  final DateTime start;
  DateTime? end;
  final List<WorkoutEx> exs;

  /// Hører til programmet man følger (planen).
  final bool plan;

  /// Antall drag og sekunder per drag, for økter med intervallklokka.
  final (int, int)? intervals;

  /// Ruten, for turer ute.
  final Trip? trip;
  Workout(this.name, this.start, this.exs,
      {this.end, this.plan = false, this.intervals, this.trip});
  Map<String, dynamic> toJson() => {
        'name': name,
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'exs': exs,
        'plan': plan,
        if (intervals case (final n, final s)) 'intervals': [n, s],
        'trip': ?trip,
      };
  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
      j['name'],
      DateTime.parse(j['start']),
      [for (final e in j['exs']) WorkoutEx.fromJson(e)],
      end: j['end'] == null ? null : DateTime.parse(j['end']),
      plan: j['plan'] ?? false,
      intervals: switch (j['intervals']) {
        [final int n, final int s] => (n, s),
        _ => null,
      },
      trip: j['trip'] == null ? null : Trip.fromJson(j['trip']));

  Iterable<SetLog> get doneSets =>
      exs.expand((e) => e.sets).where((s) => s.done);
  double get volume =>
      doneSets.fold(0, (a, s) => a + (s.kg ?? 0) * (s.reps ?? 0));
  /// Uten pausene for turer.
  Duration get duration => trip != null
      ? Duration(seconds: trip!.seconds)
      : (end ?? DateTime.now()).difference(start);
}

/// Minste vektøkning som gir mening: 1 kg for lette vekter, ellers 2,5 kg.
double kgStep(double kg) => kg < 20 ? 1 : 2.5;

/// Nærmeste vekt det går an å laste.
double loadable(double kg) {
  final s = kgStep(kg), r = (kg / s).round() * s;
  return r > 0 ? r : s;
}

/// Vekten som gir [reps] reps når det beste settet tilsier [e1rm] (Epley).
double repWeight(double e1rm, int reps) =>
    reps <= 1 ? e1rm : e1rm / (1 + reps / 30);

/// Vekten i et droppsett: omtrent 40 % lettere.
double dropWeight(double kg) => loadable(kg * 0.6);

/// Arbeidsvekt for 3 × 12: 10-repsvekten minus 15 %, rundet til nærmeste
/// vekt det går an å laste.
double workingWeight(double tenRep) => loadable(tenRep * 0.85);

/// Vektene det går an å gå ned til fra [kg], tyngst først og med [kg] øverst.
List<double> lighter(double kg) {
  final out = [kg];
  while (out.length < 25) {
    final v = out.last, s = v <= 20 ? 1.0 : 2.5;
    // Neste hele trinn under, også når vekten ligger mellom to trinn.
    final next = ((v / s).ceil() - 1) * s;
    if (next <= 0) break;
    out.add(next);
  }
  return out;
}

/// Økningen per uke, som andel av startvekten. Startvekten er 85 % av
/// 10-repsvekten, så i uke 8 løftes omtrent 10-repsvekten 12 ganger.
const weeklyRise = 0.025;

/// Vekt og ekstra reps etter [level] ukentlige økninger fra [base]. En uke der
/// økningen er for liten til å lastes på stanga, gir én rep mer i stedet.
(double, int) raised(double base, int level) {
  final step = kgStep(base);
  var kg = base, extra = 0;
  for (var l = 1; l <= level; l++) {
    final next = base + (base * weeklyRise * l / step).round() * step;
    if (next > kg) {
      kg = next;
      extra = 0;
    } else {
      extra++;
    }
  }
  return (kg, extra);
}

class Plan {
  /// Null for 8-ukersprogrammet.
  final Ryp? ryp;

  /// Runde i RYP, og når den ble fullført.
  final int round;
  DateTime? ended;
  int get weeks => ryp == null ? 8 : Ryp.weeks;
  String get title => ryp?.title ?? '8-ukersprogrammet';
  final int perWeek;
  final List<Program> days;
  final Map<String, double> tests; // vekt brukeren klarer maks 10 ganger
  /// Startvekt før ukentlige økninger. I RYP er det testvekten prosentene
  /// regnes av.
  final Map<String, double> weights;
  final Map<String, int> levels; // antall ukentlige økninger så langt
  final Map<String, int> cleared; // uka alle settene sist ble klart
  int done;
  Plan(this.perWeek, this.days, this.tests, this.weights,
      {this.done = 0,
      this.ryp,
      this.round = 1,
      this.ended,
      Map<String, int>? levels,
      Map<String, int>? cleared})
      : levels = levels ?? {},
        cleared = cleared ?? {};

  /// Øker én gang når alle settene ble klart i en tidligere uke.
  int level(String exId) =>
      (levels[exId] ?? 0) + ((cleared[exId] ?? week) < week ? 1 : 0);

  /// Vekt og ekstra reps for neste økt. Null uten starttest.
  (double, int)? target(String exId) => switch (weights[exId]) {
        final base? when base > 0 && ryp != null =>
          (loadable(base * ryp!.factor(done)), 0),
        final base? when base > 0 => raised(base, level(exId)),
        _ => null,
      };

  void setBase(String exId, double? kg) {
    levels.remove(exId);
    cleared.remove(exId);
    kg == null ? weights.remove(exId) : weights[exId] = kg;
  }

  /// Oppdaterer planen etter en økt. Bruker man en annen vekt enn planlagt,
  /// flyttes startvekten like mye.
  void log(WorkoutEx e) {
    final id = e.exId;
    if (ryp case final r?) {
      // Vektene følger økta uansett. Bare en annen vekt enn planlagt flytter
      // utgangspunktet.
      if (!days.any((d) => d.items.any((i) => i.exId == id))) return;
      final used = e.lowered ??
          e.sets
              .where((s) => s.done && !s.drop)
              .fold<double>(0.0, (a, s) => (s.kg ?? 0) > a ? s.kg! : a);
      if (used > 0 && used != target(id)?.$1) {
        weights[id] = used / r.factor(done);
      }
      return;
    }
    void clear() => e.sets.every((s) => s.done && (s.reps ?? 0) >= e.target)
        ? cleared[id] = week
        : cleared.remove(id);
    // Satt ned: start derfra, også når et tyngre sett ble gjort først.
    if (e.lowered case final kg?) {
      setBase(id, kg);
      clear();
      return;
    }
    final top = e.sets
        .where((s) => s.done)
        .fold(0.0, (a, s) => (s.kg ?? 0) > a ? s.kg! : a);
    if (top <= 0) return;
    final now = target(id), l = level(id);
    if (now == null) {
      setBase(id, top);
    } else {
      final base = weights[id]! + top - now.$1;
      if (base > 0) {
        weights[id] = base;
        levels[id] = l;
      } else {
        setBase(id, top);
      }
    }
    clear();
  }

  /// Foreslår lavere vekt til neste økt når [e], fra økta som akkurat er ført,
  /// manglet reps. Gir (planlagt, foreslått) vekt, eller null når planen er
  /// overkommelig. 8-ukersprogrammet holder vekten av seg selv.
  (double, double)? ease(WorkoutEx e) {
    final r = ryp, planned = target(e.exId)?.$1;
    if (r == null || planned == null || finished) return null;
    final sets = e.sets.where((s) => s.done && !s.drop && (s.kg ?? 0) > 0);
    if (!sets.any((s) => (s.reps ?? 0) < e.target)) return null;
    // Alle settene skal klares, så det svakeste bestemmer.
    final weakest = sets.map((s) => s.e1rm).reduce((a, b) => a < b ? a : b);
    var kg = repWeight(weakest, r.reps(done));
    if (kg < planned * .8) kg = planned * .8;
    final step = kgStep(kg);
    kg = (kg / step + 1e-6).floor() * step;
    return kg > 0 && kg < planned ? (planned, kg) : null;
  }

  int get total => weeks * perWeek;
  bool get finished => done >= total;
  int get week => done ~/ perWeek + 1;
  Program get next {
    final d = days[done % days.length], r = ryp;
    if (r == null) return d;
    return Program(d.id, d.name, [
      for (final i in d.items)
        if (store.ex(i.exId).kind == Kind.vekt)
          ProgramItem(
              i.exId, i.rypSets(r, done), r.reps(done), i.rest, i.slot)
        else
          i.copy()
    ]);
  }

  /// Om øvelsen avsluttes med droppsett i neste økt.
  bool drops(Exercise e) =>
      ryp != null && (_item(e.id)?.rypDrop(ryp!, done) ?? false);

  ProgramItem? _item(String exId) => days
      .expand((d) => d.items)
      .where((i) => i.exId == exId)
      .firstOrNull;

  /// Oppvarmingssett for neste økt, som (kg, reps).
  List<(double, int)> warmup(Exercise e) => [
        if ((weights[e.id], ryp) case (final base?, final r?)
            when _item(e.id)?.rypWarm(r) ?? false)
          for (final (f, reps) in r.warmup(done))
            (loadable(base * f), reps)
      ];
  List<Exercise> get weightExercises => {
        for (final d in days)
          for (final i in d.items) i.exId
      }.map(store.ex).where((e) => e.kind == Kind.vekt).toList();

  Map<String, dynamic> toJson() => {
        'perWeek': perWeek,
        'days': days,
        'tests': tests,
        'weights': weights,
        'levels': levels,
        'cleared': cleared,
        'done': done,
        'ryp': ?ryp?.name,
        if (ryp != null) 'round': round,
        'ended': ?ended?.toIso8601String(),
      };
  static Map<String, double> _kg(Map m) =>
      {for (final e in m.entries) e.key as String: (e.value as num).toDouble()};
  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
      j['perWeek'],
      [for (final d in j['days']) Program.fromJson(d)],
      _kg(j['tests']),
      _kg(j['weights']),
      done: j['done'],
      ryp: Ryp.values.asNameMap()[j['ryp']],
      round: j['round'] ?? 1,
      ended: DateTime.tryParse(j['ended'] ?? ''),
      levels: Map<String, int>.from(j['levels'] ?? const {}),
      cleared: Map<String, int>.from(j['cleared'] ?? const {}));
}

const builtIn = <Exercise>[
  Exercise('kneboy', 'Knebøy', 'Bein'),
  Exercise('frontboy', 'Frontbøy', 'Bein'),
  Exercise('beinpress', 'Beinpress', 'Bein'),
  Exercise('utfall', 'Utfall med manualer', 'Bein'),
  Exercise('legext', 'Leg extension', 'Bein'),
  Exercise('legcurl', 'Leg curl', 'Bein'),
  Exercise('tahev', 'Tåhev', 'Bein'),
  Exercise('hipthrust', 'Hip thrust', 'Bein'),
  Exercise('kneboy_kropp', 'Knebøy uten vekt', 'Bein', Kind.kropp),
  Exercise('utfall_kropp', 'Utfall uten vekt', 'Bein', Kind.kropp),
  Exercise('seteloft', 'Seteløft', 'Bein', Kind.kropp),
  Exercise('markloft', 'Markløft', 'Rygg'),
  Exercise('rdl', 'Rumensk markløft', 'Rygg'),
  Exercise('roing', 'Stående roing', 'Rygg'),
  Exercise('manualroing', 'Enarms manualroing', 'Rygg'),
  Exercise('kabelroing', 'Sittende kabelroing', 'Rygg'),
  Exercise('nedtrekk', 'Nedtrekk', 'Rygg'),
  Exercise('pullups', 'Pull-ups', 'Rygg', Kind.kropp),
  Exercise('rygghev', 'Rygghev', 'Rygg', Kind.kropp),
  Exercise('benk', 'Benkpress', 'Bryst'),
  Exercise('skrabenk', 'Skråbenk med manualer', 'Bryst'),
  Exercise('flies', 'Flies', 'Bryst'),
  Exercise('pushups', 'Armhevinger', 'Bryst', Kind.kropp),
  Exercise('dips', 'Dips', 'Bryst', Kind.kropp),
  Exercise('skulderpress', 'Skulderpress', 'Skuldre'),
  Exercise('sidehev', 'Sidehev', 'Skuldre'),
  Exercise('facepull', 'Face pull', 'Skuldre'),
  Exercise('bicepscurl', 'Bicepscurl', 'Armer'),
  Exercise('hammercurl', 'Hammercurl', 'Armer'),
  Exercise('triceps', 'Triceps pushdown', 'Armer'),
  Exercise('fransk', 'Fransk press', 'Armer'),
  Exercise('planke', 'Planke', 'Mage', Kind.tid),
  Exercise('sideplanke', 'Sideplanke', 'Mage', Kind.tid),
  Exercise('situps', 'Sit-ups', 'Mage', Kind.kropp),
  Exercise('beinhev', 'Hengende beinhev', 'Mage', Kind.kropp),
  Exercise('burpees', 'Burpees', 'Kondisjon', Kind.kropp),
  Exercise('mountain', 'Mountain climbers', 'Kondisjon', Kind.tid),

  // Flere øvelser, alfabetisk innen hver muskelgruppe
  Exercise('abduktor', 'Abduktormaskin (utover)', 'Bein'),
  Exercise('adduktor', 'Adduktormaskin (innover)', 'Bein'),
  Exercise('ankelsirkler', 'Ankelsirkler', 'Bein', Kind.kropp),
  Exercise('utfall_bak', 'Bakoverutfall med manualer', 'Bein'),
  Exercise('utfall_bakstang', 'Bakoverutfall med stang', 'Bein'),
  Exercise('beinpress_hack', 'Beinpress i hackmaskin', 'Bein'),
  Exercise('beinpress_bred', 'Beinpress med bred fotstilling', 'Bein'),
  Exercise('beinpress_smal', 'Beinpress med smal fotstilling', 'Bein'),
  Exercise('bulgarsk', 'Bulgarsk utfall', 'Bein'),
  Exercise('fartsboy', 'Eksplosiv knebøy med stang', 'Bein'),
  Exercise('splittboy', 'Ettbeins knebøy med stang', 'Bein'),
  Exercise('ettbeinsboy', 'Ettbeins knebøy med støtte bak', 'Bein'),
  Exercise('flutter', 'Flutter kicks på magen', 'Bein', Kind.tid),
  Exercise('frontboks', 'Frontbøy til benk', 'Bein'),
  Exercise('goblet', 'Goblet squat', 'Bein'),
  Exercise('utfall_gaa', 'Gående utfall med manualer', 'Bein'),
  Exercise('utfall_gaastang', 'Gående utfall med stang', 'Bein'),
  Exercise('hacksquat', 'Hack squat i maskin', 'Bein'),
  Exercise('hack_smith', 'Hack squat i Smith-maskin', 'Bein'),
  Exercise('hack_stang', 'Hack squat med stang', 'Bein'),
  Exercise('hofteadd', 'Hofteadduksjon i kabel', 'Bein'),
  Exercise('jefferson', 'Jefferson-knebøy', 'Bein'),
  Exercise('setekick', 'Kabelkickback for setet', 'Bein'),
  Exercise('smithboy', 'Knebøy i Smith-maskin', 'Bein'),
  Exercise('bredboy', 'Knebøy med bred fotstilling', 'Bein'),
  Exercise('manualboy', 'Knebøy med manualer', 'Bein'),
  Exercise('smalboy', 'Knebøy med smal fotstilling', 'Bein'),
  Exercise('overheadboy', 'Knebøy med stang over hodet', 'Bein'),
  Exercise('strikkboy', 'Knebøy med strikk', 'Bein', Kind.kropp),
  Exercise('boksboy', 'Knebøy til benk', 'Bein'),
  Exercise('manualboks', 'Knebøy til benk med manualer', 'Bein'),
  Exercise('knesirkler', 'Knesirkler', 'Bein', Kind.kropp),
  Exercise('liggboy', 'Liggende knebøy i maskin', 'Bein'),
  Exercise('legcurl_ligg', 'Liggende leg curl', 'Bein'),
  Exercise('nordic_rev', 'Omvendt nordic curl', 'Bein', Kind.kropp),
  Exercise('tahev_omvendt', 'Omvendt tåhev i Smith-maskin', 'Bein'),
  Exercise('utfall_side', 'Sideutfall med stang', 'Bein'),
  Exercise('sissy', 'Sissy squat', 'Bein'),
  Exercise('veggsitt', 'Sitte mot vegg', 'Bein', Kind.tid),
  Exercise('tahev_ett', 'Sittende ettbeins tåhev', 'Bein'),
  Exercise('tahev_sitt', 'Sittende tåhev i maskin', 'Bein'),
  Exercise('tahev_sittstang', 'Sittende tåhev med stang', 'Bein'),
  Exercise('hack_smal', 'Smal hack squat', 'Bein'),
  Exercise('splitt_smith', 'Splittbøy i Smith-maskin', 'Bein'),
  Exercise('stepup', 'Step-up med manualer', 'Bein'),
  Exercise('stepup_stang', 'Step-up med stang', 'Bein'),
  Exercise('legcurl_staa', 'Stående leg curl', 'Bein'),
  Exercise('legcurl_kropp', 'Stående leg curl uten vekt', 'Bein', Kind.kropp),
  Exercise('sumoboy', 'Sumoknebøy med manual', 'Bein'),
  Exercise('sumomark', 'Sumomarkløft', 'Bein'),
  Exercise('tahev_press', 'Tåhev i beinpress', 'Bein'),
  Exercise('tahev_donkey', 'Tåhev med partner på ryggen', 'Bein', Kind.kropp),
  Exercise('tahev_stang', 'Tåhev med stang', 'Bein'),
  Exercise('tahev_strikk', 'Tåhev med strikk', 'Bein', Kind.kropp),
  Exercise('tahev_kropp', 'Tåhev uten vekt', 'Bein', Kind.kropp),
  Exercise('utfall_stang', 'Utfall med stang', 'Bein'),
  Exercise('tahev_vugg', 'Vuggende tåhev med stang', 'Bein'),
  Exercise('zercher', 'Zercher-knebøy', 'Bein'),
  Exercise('chinups', 'Chin-ups', 'Rygg', Kind.kropp),
  Exercise('chins', 'Chins med smalt parallellgrep', 'Rygg', Kind.kropp),
  Exercise('mark_side', 'Enarms sidemarkløft', 'Rygg'),
  Exercise('goodmorning', 'Good morning', 'Rygg'),
  Exercise('goodmorning_smith', 'Good morning i Smith-maskin', 'Rygg'),
  Exercise('vroing', 'Kabelroing med V-grep', 'Rygg'),
  Exercise('smithmark', 'Markløft i Smith-maskin', 'Rygg'),
  Exercise('manualmark', 'Markløft med manualer', 'Rygg'),
  Exercise('meadows', 'Meadows-roing', 'Rygg'),
  Exercise('pushdown_skra', 'Nedpress i kabel på skråbenk', 'Rygg'),
  Exercise('strakpress', 'Nedpress med strake armer', 'Rygg'),
  Exercise('nedtrekk_skive', 'Nedtrekk i skivemaskin', 'Rygg'),
  Exercise('nedtrekk_under', 'Nedtrekk med undergrep', 'Rygg'),
  Exercise('nedtrekk_v', 'Nedtrekk med V-grep', 'Rygg'),
  Exercise('nedtrekk_skra', 'Nedtrekk på skråbenk', 'Rygg'),
  Exercise('invertert', 'Omvendt roing', 'Rygg', Kind.kropp),
  Exercise('pendlay', 'Pendlay-roing', 'Rygg'),
  Exercise('pullups_bred', 'Pull-ups med bredt grep', 'Rygg', Kind.kropp),
  Exercise('pullups_ass', 'Pull-ups med hjelp i maskin', 'Rygg', Kind.kropp),
  Exercise('pullover_boyd', 'Pullover med bøyde armer', 'Rygg'),
  Exercise('pullover', 'Pullover med manual', 'Rygg'),
  Exercise('pullover_stang', 'Pullover med stang', 'Rygg'),
  Exercise('pullover_decline', 'Pullover med stang på nedoverbenk', 'Rygg'),
  Exercise('maskinroing', 'Roing i maskin', 'Rygg'),
  Exercise('skiveroing', 'Roing i skivemaskin', 'Rygg'),
  Exercise('manualroing_to', 'Roing med to manualer', 'Rygg'),
  Exercise('rygghev_ball', 'Rygghev på ball', 'Rygg', Kind.kropp),
  Exercise('shrugs_kabel', 'Shrugs i kabel', 'Rygg'),
  Exercise('shrugs_smith', 'Shrugs i Smith-maskin', 'Rygg'),
  Exercise('shrugs_manual', 'Shrugs med manualer', 'Rygg'),
  Exercise('shrugs_stang', 'Shrugs med stang', 'Rygg'),
  Exercise('sternumchins', 'Sternum chin-ups', 'Rygg', Kind.kropp),
  Exercise('roing_under', 'Stående roing med undergrep', 'Rygg'),
  Exercise('superman', 'Supermann', 'Rygg', Kind.kropp),
  Exercise('tbar', 'T-bar-roing', 'Rygg'),
  Exercise('pushups_hoy', 'Armhevinger med beina høyt', 'Bryst', Kind.kropp),
  Exercise('pushups_ball_enarm', 'Armhevinger med én hånd på ball', 'Bryst', Kind.kropp),
  Exercise('pushups_ball', 'Armhevinger på ball', 'Bryst', Kind.kropp),
  Exercise('pushups_bosu', 'Armhevinger på bosuball', 'Bryst', Kind.kropp),
  Exercise('benk_smith', 'Benkpress i Smith-maskin', 'Bryst'),
  Exercise('benk_bred', 'Benkpress med bredt grep', 'Bryst'),
  Exercise('benk_manual', 'Benkpress med manualer', 'Bryst'),
  Exercise('kryss_strikk', 'Brystkryss med strikk', 'Bryst', Kind.kropp),
  Exercise('brystpress', 'Brystpress i maskin', 'Bryst'),
  Exercise('decline', 'Decline benkpress', 'Bryst'),
  Exercise('decline_bred', 'Decline benkpress med bredt grep', 'Bryst'),
  Exercise('decline_manual', 'Decline benkpress med manualer', 'Bryst'),
  Exercise('brystpress_decline', 'Decline brystpress i maskin', 'Bryst'),
  Exercise('benk_enarm', 'Enarms benkpress med manual', 'Bryst'),
  Exercise('flies_enarm', 'Enarms flies', 'Bryst'),
  Exercise('gulvpress_enarm', 'Enarms gulvpress med stang', 'Bryst'),
  Exercise('flies_kabel', 'Flies i kabel på benk', 'Bryst'),
  Exercise('flies_skrakabel', 'Flies i kabel på skråbenk', 'Bryst'),
  Exercise('pecdeck', 'Flies i maskin', 'Bryst'),
  Exercise('flies_decline', 'Flies på nedoverbenk', 'Bryst'),
  Exercise('flies_skra', 'Flies på skråbenk', 'Bryst'),
  Exercise('kryss_nedre', 'Kabelflies for nedre bryst', 'Bryst'),
  Exercise('kryss_lav', 'Kabelflies nedenfra', 'Bryst'),
  Exercise('kabelkryss', 'Kabelkryss', 'Bryst'),
  Exercise('flatpress', 'Liggende brystpress i maskin', 'Bryst'),
  Exercise('flies_sittkabel', 'Sittende flies i kabel', 'Bryst'),
  Exercise('kabelpress_skra', 'Skrå brystpress i kabel', 'Bryst'),
  Exercise('brystpress_skra', 'Skrå brystpress i maskin', 'Bryst'),
  Exercise('skrabenk_smith', 'Skråbenk i Smith-maskin', 'Bryst'),
  Exercise('hammerbenk', 'Skråbenk med hammergrep', 'Bryst'),
  Exercise('skrabenk_stang', 'Skråbenk med stang', 'Bryst'),
  Exercise('flies_vri', 'Skråflies med vridning', 'Bryst'),
  Exercise('skrabenk_strikk', 'Skråpress med strikk', 'Bryst', Kind.kropp),
  Exercise('arnold', 'Arnoldpress', 'Skuldre'),
  Exercise('ballsirkler', 'Ballsirkler mot vegg', 'Skuldre', Kind.kropp),
  Exercise('cubanpress', 'Cuban press', 'Skuldre'),
  Exercise('opptrekk_enarm', 'Enarms opptrekk med manual', 'Skuldre'),
  Exercise('ettarmspress', 'Enarms skulderpress med manual', 'Skuldre'),
  Exercise('fronthev_kabel', 'Fronthev i kabel', 'Skuldre'),
  Exercise('fronthev', 'Fronthev med manualer', 'Skuldre'),
  Exercise('fronthev_stang', 'Fronthev med stang', 'Skuldre'),
  Exercise('innrotasjon', 'Innoverrotasjon i kabel', 'Skuldre'),
  Exercise('jernkors', 'Jernkors med manualer', 'Skuldre'),
  Exercise('bakhev_enarm', 'Liggende enarms bakhev', 'Skuldre'),
  Exercise('fronthev_pullover', 'Liggende fronthev og pullover', 'Skuldre'),
  Exercise('flies_bakligg', 'Liggende omvendte flies', 'Skuldre'),
  Exercise('flies_omvendt', 'Omvendte flies', 'Skuldre'),
  Exercise('flies_bakkabel', 'Omvendte flies i kabel', 'Skuldre'),
  Exercise('flies_bakmaskin', 'Omvendte flies i maskin', 'Skuldre'),
  Exercise('flies_bakstrikk', 'Omvendte flies med strikk', 'Skuldre', Kind.kropp),
  Exercise('pikepush', 'Pike push-ups', 'Skuldre', Kind.kropp),
  Exercise('bakroing_smith', 'Roing for bakre skulder i Smith-maskin', 'Skuldre'),
  Exercise('sidehev_kabel', 'Sidehev i kabel', 'Skuldre'),
  Exercise('sidehev_maskin', 'Sidehev i maskin', 'Skuldre'),
  Exercise('sittbakkabel', 'Sittende omvendte flies i kabel', 'Skuldre'),
  Exercise('maskinpress', 'Skulderpress i maskin', 'Skuldre'),
  Exercise('manualpress', 'Skulderpress med manualer', 'Skuldre'),
  Exercise('skrapress', 'Skulderpress på skråbenk', 'Skuldre'),
  Exercise('nakke_front', 'Statisk nakkepress fram og bak', 'Skuldre', Kind.tid),
  Exercise('nakke_side', 'Statisk nakkepress til siden', 'Skuldre', Kind.tid),
  Exercise('opptrekk_kabel', 'Stående opptrekk i kabel', 'Skuldre'),
  Exercise('opptrekk_smith', 'Stående opptrekk i Smith-maskin', 'Skuldre'),
  Exercise('opptrekk_manual', 'Stående opptrekk med manualer', 'Skuldre'),
  Exercise('opptrekk', 'Stående opptrekk med stang', 'Skuldre'),
  Exercise('opptrekk_strikk', 'Stående opptrekk med strikk', 'Skuldre', Kind.kropp),
  Exercise('staapress', 'Stående skulderpress', 'Skuldre'),
  Exercise('benkdips', 'Benkdips', 'Armer', Kind.kropp),
  Exercise('benk_undergrep', 'Benkpress med undergrep', 'Armer'),
  Exercise('kabelcurl', 'Bicepscurl i kabel', 'Armer'),
  Exercise('maskincurl', 'Bicepscurl i maskin', 'Armer'),
  Exercise('curl_vsitt', 'Bicepscurl i V-sitt', 'Armer'),
  Exercise('ezcurl', 'Bicepscurl med EZ-stang', 'Armer'),
  Exercise('stangcurl', 'Bicepscurl med stang', 'Armer'),
  Exercise('curl_ball', 'Bicepscurl på ball', 'Armer'),
  Exercise('curl_ettbein', 'Bicepscurl på ett bein', 'Armer'),
  Exercise('skracurl', 'Bicepscurl på skråbenk', 'Armer'),
  Exercise('curl_hoybenk', 'Curl liggende på høy benk', 'Armer'),
  Exercise('curl_mage', 'Curl liggende på magen på skråbenk', 'Armer'),
  Exercise('curl_ballbein', 'Curl med ett bein på ball', 'Armer'),
  Exercise('ballcurl', 'Curl med medisinball på ball', 'Armer'),
  Exercise('curl_skrastang', 'Curl med stang på skråbenk', 'Armer'),
  Exercise('curl_ballpress', 'Curl og press over hodet på ball', 'Armer'),
  Exercise('fransk_declez', 'Decline fransk press med EZ-stang', 'Armer'),
  Exercise('fransk_declman', 'Decline fransk press med manualer', 'Armer'),
  Exercise('dipsmaskin', 'Dips i maskin', 'Armer'),
  Exercise('kabelcurl_over', 'Dobbel kabelcurl i skulderhøyde', 'Armer'),
  Exercise('dragcurl', 'Drag curl', 'Armer'),
  Exercise('stangcurl_enarm', 'Enarms curl med stang', 'Armer'),
  Exercise('curl_overbenk', 'Enarms curl over skråbenk', 'Armer'),
  Exercise('triceps_pron', 'Enarms fransk press med overgrep', 'Armer'),
  Exercise('triceps_sup', 'Enarms fransk press med undergrep', 'Armer'),
  Exercise('kabelcurl_enarm', 'Enarms kabelcurl', 'Armer'),
  Exercise('triceps_lavenarm', 'Enarms triceps fra lav kabel', 'Armer'),
  Exercise('triceps_enarm', 'Enarms triceps over hodet', 'Armer'),
  Exercise('triceps_enover', 'Enarms triceps over hodet i kabel', 'Armer'),
  Exercise('triceps_enkabel', 'Enarms triceps pushdown', 'Armer'),
  Exercise('ezcurl_smal', 'EZ-curl med smalt grep', 'Armer'),
  Exercise('triceps_boyd2', 'Foroverbøyd triceps, to armer', 'Armer'),
  Exercise('triceps_boyd', 'Foroverbøyd triceps, én arm', 'Armer'),
  Exercise('fransk_bakhode', 'Fransk press bak hodet', 'Armer'),
  Exercise('fransk_manual', 'Fransk press med manualer', 'Armer'),
  Exercise('fransk_en', 'Fransk press med én manual', 'Armer'),
  Exercise('fransk_ansikt', 'Fransk press over ansiktet', 'Armer'),
  Exercise('fransk_skra', 'Fransk press på skråbenk', 'Armer'),
  Exercise('taucurl', 'Hammercurl med tau', 'Armer'),
  Exercise('hammer_kryss', 'Hammercurl på tvers', 'Armer'),
  Exercise('jmpress', 'JM-press', 'Armer'),
  Exercise('curl_boy', 'Knebøy med bicepscurl', 'Armer'),
  Exercise('triceps_konskabel', 'Knestående konsentrert triceps i kabel', 'Armer'),
  Exercise('triceps_knekabel', 'Knestående triceps i kabel', 'Armer'),
  Exercise('konsentrasjon', 'Konsentrasjonscurl', 'Armer'),
  Exercise('kons_ball', 'Konsentrasjonscurl på ball', 'Armer'),
  Exercise('kabelcurl_hoy', 'Liggende curl i høy kabel', 'Armer'),
  Exercise('curl_ligg', 'Liggende curl med manualer', 'Armer'),
  Exercise('kabelcurl_ligg', 'Liggende kabelcurl', 'Armer'),
  Exercise('triceps_lavkabel', 'Liggende triceps fra lav kabel', 'Armer'),
  Exercise('triceps_liggkabel', 'Liggende triceps i kabel', 'Armer'),
  Exercise('curl_omvendt', 'Omvendt curl med manualer', 'Armer'),
  Exercise('skivecurl', 'Omvendt curl med vektskive', 'Armer'),
  Exercise('triceps_revers', 'Omvendt tricepsstrekk med stang', 'Armer'),
  Exercise('preacher_kabel', 'Preacher curl i kabel', 'Armer'),
  Exercise('preacher_maskin', 'Preacher curl i maskin', 'Armer'),
  Exercise('preacher_hammer', 'Preacher curl med hammergrep', 'Armer'),
  Exercise('preacher_manual', 'Preacher curl med manual', 'Armer'),
  Exercise('preacher', 'Preacher curl med stang', 'Armer'),
  Exercise('preacher_to', 'Preacher curl med to manualer', 'Armer'),
  Exercise('preacher_zottman', 'Preacher Zottman-curl', 'Armer'),
  Exercise('sittcurl', 'Sittende bicepscurl', 'Armer'),
  Exercise('curl_sittinner', 'Sittende curl for indre biceps', 'Armer'),
  Exercise('triceps_sittboyd2', 'Sittende foroverbøyd triceps, to armer', 'Armer'),
  Exercise('triceps_sittboyd', 'Sittende foroverbøyd triceps, én arm', 'Armer'),
  Exercise('kons_stang', 'Sittende konsentrasjonscurl med stang', 'Armer'),
  Exercise('triceps_sittman', 'Sittende triceps over hodet med manual', 'Armer'),
  Exercise('triceps_sittstang', 'Sittende triceps over hodet med stang', 'Armer'),
  Exercise('curl_skrainner', 'Skråcurl for indre biceps', 'Armer'),
  Exercise('curl_skrautover', 'Skråcurl med armene ut', 'Armer'),
  Exercise('smalbenk', 'Smal benkpress', 'Armer'),
  Exercise('smalbenk_smith', 'Smal benkpress i Smith-maskin', 'Armer'),
  Exercise('smal_skull', 'Smal decline benk til fransk press', 'Armer'),
  Exercise('smalpress_hake', 'Smal press mot haka', 'Armer'),
  Exercise('pushups_smal', 'Smale armhevinger', 'Armer', Kind.kropp),
  Exercise('spidercurl', 'Spider curl', 'Armer'),
  Exercise('stangcurl_bred', 'Stangcurl med bredt grep', 'Armer'),
  Exercise('stangcurl_smal', 'Stangcurl med smalt grep', 'Armer'),
  Exercise('curl_inner', 'Stående curl for indre biceps', 'Armer'),
  Exercise('triceps_staastang', 'Stående triceps over hodet med stang', 'Armer'),
  Exercise('tatepress', 'Tate press', 'Armer'),
  Exercise('triceps_skrakabel', 'Triceps i kabel på skråbenk', 'Armer'),
  Exercise('triceps_maskin', 'Triceps i maskin', 'Armer'),
  Exercise('triceps_kick', 'Triceps kickback', 'Armer'),
  Exercise('kick_kabel', 'Triceps kickback i kabel', 'Armer'),
  Exercise('triceps_handkle', 'Triceps med håndkle og partner', 'Armer', Kind.kropp),
  Exercise('triceps_kabel', 'Triceps over hodet i kabel', 'Armer'),
  Exercise('triceps_over', 'Triceps over hodet med manual', 'Armer'),
  Exercise('triceps_tau', 'Triceps pushdown med tau', 'Armer'),
  Exercise('triceps_under', 'Triceps pushdown med undergrep', 'Armer'),
  Exercise('triceps_v', 'Triceps pushdown med V-grep', 'Armer'),
  Exercise('triceps_skraman', 'Triceps på skråbenk med manualer', 'Armer'),
  Exercise('dips_triceps', 'Triceps-dips', 'Armer', Kind.kropp),
  Exercise('altcurl', 'Vekselvis bicepscurl', 'Armer'),
  Exercise('curl_strikk', 'Vekselvis curl med strikk', 'Armer', Kind.kropp),
  Exercise('hammer_alt', 'Vekselvis hammercurl', 'Armer'),
  Exercise('zottman', 'Zottman-curl', 'Armer'),
  Exercise('bjorn', 'Bjørneplanke', 'Mage', Kind.tid),
  Exercise('crunches', 'Crunches', 'Mage', Kind.kropp),
  Exercise('crunch_beinball', 'Crunches med beina på ball', 'Mage', Kind.kropp),
  Exercise('crunch_ball', 'Crunches på ball', 'Mage', Kind.kropp),
  Exercise('crunch_decline', 'Crunches på skråbenk', 'Mage', Kind.kropp),
  Exercise('fuglhund', 'Fuglehund', 'Mage', Kind.kropp),
  Exercise('hollow', 'Hollow hold', 'Mage', Kind.tid),
  Exercise('crunch_kabel', 'Kabelcrunch', 'Mage'),
  Exercise('ballinntrekk', 'Kneinntrekk på ball', 'Mage', Kind.kropp),
  Exercise('beinhev_ligg', 'Liggende beinhev', 'Mage', Kind.kropp),
  Exercise('crunch_omvendt', 'Omvendte crunches', 'Mage', Kind.kropp),
  Exercise('sideboy', 'Sidebøy med manual', 'Mage'),
  Exercise('sideboy_ball', 'Sidebøy på ball med vekt', 'Mage'),
  Exercise('crunch_skra', 'Skrå crunches', 'Mage', Kind.kropp),
  Exercise('crunch_declskra', 'Skrå crunches på nedoverbenk', 'Mage', Kind.kropp),
  Exercise('magedrag', 'Statisk mageinndragning', 'Mage', Kind.tid),
  Exercise('rollout_staa', 'Stående utrulling med stang', 'Mage', Kind.kropp),
  Exercise('sykkelcrunch', 'Sykkelcrunches', 'Mage', Kind.kropp),
  Exercise('rollout', 'Utrulling med stang', 'Mage', Kind.kropp),
  Exercise('vups', 'V-ups', 'Mage', Kind.kropp),
  Exercise('snatch_enarm', 'Enarms rykk med stang', 'Kondisjon'),
  Exercise('hoppetau', 'Hoppetau', 'Kondisjon', Kind.tid),
  Exercise('hoyekne', 'Høye kneløft', 'Kondisjon', Kind.tid),
  Exercise('inchworm', 'Inchworm', 'Kondisjon', Kind.kropp),
  Exercise('kbswing', 'Kettlebell swing', 'Kondisjon'),
  Exercise('kneboyhopp', 'Knebøyhopp', 'Kondisjon', Kind.kropp),
  Exercise('mark_curl', 'Markløft med bicepscurl', 'Kondisjon'),
  Exercise('sideutfall_curl', 'Sideutfall med bicepscurl', 'Kondisjon'),
  Exercise('stepup_curl', 'Step-up med bicepscurl', 'Kondisjon'),
  Exercise('thruster', 'Thrusters med manualer', 'Kondisjon'),
  Exercise('utfall_bowling', 'Utfall med ball og bowlingsving', 'Kondisjon'),
  Exercise('utfall_curl', 'Utfall med bicepscurl', 'Kondisjon'),
  Exercise('utfallshopp', 'Utfallshopp', 'Kondisjon', Kind.kropp),
];

const muscles = [
  'Bein', 'Rygg', 'Bryst', 'Skuldre', 'Armer', 'Mage', 'Kondisjon' //
];

/// Tre helkroppsdager: hver dag har bein, press og trekk, og øvelsene varierer
/// slik at alle store muskelgrupper trenes to til tre ganger i uka.
List<Program> fullBodyPrograms() => [
      Program('hk_1', 'Helkropp dag 1', [
        ProgramItem('kneboy', 3, 12, 120),
        ProgramItem('benk', 3, 12, 120),
        ProgramItem('kabelroing', 3, 12, 90),
        ProgramItem('legcurl', 3, 12, 60),
        ProgramItem('sidehev', 3, 12, 60),
        ProgramItem('planke', 3, 40, 60),
      ]),
      Program('hk_2', 'Helkropp dag 2', [
        ProgramItem('rdl', 3, 12, 120),
        ProgramItem('skulderpress', 3, 12, 120),
        ProgramItem('nedtrekk', 3, 12, 90),
        ProgramItem('utfall', 3, 12, 90),
        ProgramItem('bicepscurl', 3, 12, 60),
        ProgramItem('triceps', 3, 12, 60),
      ]),
      Program('hk_3', 'Helkropp dag 3', [
        ProgramItem('beinpress', 3, 12, 120),
        ProgramItem('skrabenk', 3, 12, 90),
        ProgramItem('manualroing', 3, 12, 90),
        ProgramItem('hipthrust', 3, 12, 90),
        ProgramItem('facepull', 3, 12, 60),
        ProgramItem('situps', 3, 15, 60),
      ]),
    ];

List<Program> defaultPrograms() => [
      ...fullBodyPrograms(),
      Program('fk_a', 'Fullkropp A', [
        ProgramItem('kneboy', 3, 5, 180),
        ProgramItem('benk', 3, 5, 180),
        ProgramItem('roing', 3, 8, 120),
        ProgramItem('planke', 3, 45, 60),
      ]),
      Program('fk_b', 'Fullkropp B', [
        ProgramItem('markloft', 3, 5, 180),
        ProgramItem('skulderpress', 3, 6, 150),
        ProgramItem('nedtrekk', 3, 10, 120),
        ProgramItem('utfall', 3, 10, 90),
      ]),
      Program('push', 'Push: bryst, skuldre, triceps', [
        ProgramItem('benk', 4, 6, 150),
        ProgramItem('skulderpress', 3, 8, 120),
        ProgramItem('skrabenk', 3, 10, 90),
        ProgramItem('sidehev', 3, 15, 60),
        ProgramItem('triceps', 3, 12, 60),
      ]),
      Program('pull', 'Pull: rygg og biceps', [
        ProgramItem('markloft', 3, 5, 180),
        ProgramItem('nedtrekk', 3, 10, 120),
        ProgramItem('kabelroing', 3, 10, 90),
        ProgramItem('facepull', 3, 15, 60),
        ProgramItem('bicepscurl', 3, 12, 60),
      ]),
      Program('bein', 'Bein', [
        ProgramItem('kneboy', 4, 6, 180),
        ProgramItem('rdl', 3, 8, 120),
        ProgramItem('beinpress', 3, 10, 120),
        ProgramItem('legcurl', 3, 12, 60),
        ProgramItem('tahev', 4, 15, 60),
      ]),
      Program('hjemme', 'Hjemme uten utstyr', [
        ProgramItem('pushups', 3, 12, 60),
        ProgramItem('kneboy_kropp', 3, 20, 60),
        ProgramItem('utfall_kropp', 3, 16, 60),
        ProgramItem('seteloft', 3, 15, 45),
        ProgramItem('planke', 3, 40, 45),
        ProgramItem('burpees', 3, 10, 60),
      ]),
    ];

const _native = MethodChannel('treningsapp/native');
/// Som [native], men gir svaret og lar feil gå videre.
Future<T?> ask<T>(String method, [Object? arg]) async {
  try {
    return await _native.invokeMethod<T>(method, arg);
  } on MissingPluginException {
    return null; // Finnes ikke i tester.
  }
}

Future<void> native(String method, [Object? arg]) async {
  try {
    await _native.invokeMethod(method, arg);
  } on MissingPluginException {
    // Finnes ikke i tester.
  } on PlatformException catch (e) {
    debugPrint('$method: $e');
  }
}

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
DateTime weekStart(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

class Store extends ChangeNotifier {
  late SharedPreferences _prefs;
  List<Program> programs = [];
  List<Exercise> custom = [];
  List<Workout> history = []; // eldste først
  int weeklyGoal = 3;

  /// Når uketelleren sist ble nullstilt.
  DateTime? weekReset;

  /// Når framgangen sist ble nullstilt.
  DateTime? progressReset;

  /// Navnet på en AppTheme.
  String theme = 'glass';
  String textSize = 'normal';
  Workout? active;
  Plan? plan;

  /// Notater på øvelser, for eksempel hvordan apparatet skal stilles inn.
  Map<String, String> notes = {};

  /// Vekten på stanga for øvelser der brukeren har valgt en annen.
  Map<String, double> bars = {};

  /// Skivene som finnes der brukeren trener.
  Set<double> plates = {...allPlates}..remove(0.5);

  /// Fullførte runder med RYP, eldste først.
  List<Round> rounds = [];

  /// Varsel om ukesrapporten på søndager.
  bool reportReminder = true;

  /// Ukedagene man vil minnes på å trene, fra 1 for mandag, og minutter etter
  /// midnatt.
  Set<int> trainDays = {};
  int trainAt = 17 * 60;

  /// De lagrede dataene kunne ikke leses, så appen startet uten dem.
  bool unreadable = false;

  /// Påminnelsene som sist ble satt.
  String? _reminded;
  List<Food> foods = []; // skannede matvarer, etter navn

  /// Målet fra kalkulatoren. Null når det ikke er i bruk.
  Needs? needs;

  /// Styrer rettene på ukemenyen, også når det ikke er satt noe mål.
  DietPlan diet = DietPlan.balanced;

  /// Mest karbohydrat om dagen ved lavkarbo, i gram.
  int carbLimit = 20;

  /// Retter brukeren har byttet på ukemenyen, etter dag og måltid.
  Map<String, String> swaps = {};

  List<Eaten> eaten = []; // matdagboka, i den rekkefølgen den ble ført

  Fasting fasting = Fasting();

  // Hviletimer
  DateTime? restEnd;
  int restTotal = 0;
  Timer? _tick;

  List<Exercise> get exercises => [...builtIn, ...custom];
  Exercise ex(String id) => exercises.firstWhere((e) => e.id == id,
      orElse: () => Exercise(id, 'Slettet øvelse', 'Annet'));

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    programs = defaultPrograms();
    custom = [];
    history = [];
    active = null;
    plan = null;
    foods = [];
    eaten = [];
    needs = null;
    diet = DietPlan.balanced;
    carbLimit = 20;
    swaps = {};
    fasting = Fasting();
    weeklyGoal = 3;
    weekReset = null;
    progressReset = null;
    theme = 'glass';
    textSize = 'normal';
    notes = {};
    bars = {};
    plates = {...allPlates}..remove(0.5);
    rounds = [];
    reportReminder = true;
    trainDays = {};
    trainAt = 17 * 60;
    unreadable = false;
    final raw = _prefs.getString('data');
    if (raw != null) {
      try {
        _apply(raw);
      } catch (e) {
        unreadable = true;
        // Aldri overskriv uleselige data uten å ta vare på dem.
        await _prefs.setString('data_uleselig', raw);
      }
    }
    final a = _prefs.getString('active');
    if (a != null) {
      try {
        active = Workout.fromJson(jsonDecode(a));
      } catch (_) {
        await _prefs.remove('active');
      }
    }
    _remind();
    notifyListeners();
  }

  /// Leser alt før noe tas i bruk, så en ugyldig kopi ikke ødelegger noe.
  void _apply(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final p = [
      // Data fra før versjon 1.2 mangler helkroppsdagene.
      if ((j['v'] ?? 1) < 2) ...fullBodyPrograms(),
      for (final x in j['programs']) Program.fromJson(x)
    ];
    final c = [for (final x in j['custom']) Exercise.fromJson(x)];
    final h = [for (final x in j['history']) Workout.fromJson(x)];
    final g = j['goal'] as int;
    final pl = j['plan'] == null ? null : Plan.fromJson(j['plan']);
    final f = [for (final x in j['foods'] ?? const []) Food.fromJson(x)];
    final e = [for (final x in j['eaten'] ?? const []) Eaten.fromJson(x)];
    final fa = j['fasting'] == null ? Fasting() : Fasting.fromJson(j['fasting']);
    final n = Map<String, String>.from(j['notes'] ?? const {});
    final b = Plan._kg(j['bars'] ?? const {});
    final pt = {
      for (final x in j['plates'] ?? const []) (x as num).toDouble()
    };
    final ro = [for (final x in j['rounds'] ?? const []) Round.fromJson(x)];
    notes = n;
    bars = b;
    if (pt.isNotEmpty) plates = pt;
    rounds = ro;
    trainDays = {for (final d in j['trainDays'] ?? const []) d as int};
    trainAt = j['trainAt'] ?? 17 * 60;
    reportReminder = j['reportReminder'] != false;
    swaps = Map<String, String>.from(j['swaps'] ?? const {});
    diet = DietPlan.values.asNameMap()[j['diet']] ?? DietPlan.balanced;
    carbLimit = j['carbLimit'] ?? 20;
    needs = j['needs'] == null ? null : Needs.fromJson(j['needs']).copy(diet: diet, carbLimit: carbLimit);
    programs = p;
    foods = f;
    eaten = e;
    fasting = fa;
    custom = c;
    plan = pl;
    history = h..sort((a, b) => a.start.compareTo(b.start));
    weeklyGoal = g.clamp(1, 7);
    weekReset = DateTime.tryParse('${j['weekReset']}');
    progressReset = DateTime.tryParse('${j['progressReset']}');
    if (j['theme'] case final String t) theme = t;
    if (j['textSize'] case final String t) textSize = t;
  }

  String export() => jsonEncode({
        'v': 2,
        'programs': programs,
        'custom': custom,
        'history': history,
        'goal': weeklyGoal,
        'theme': theme,
        'textSize': textSize,
        'weekReset': ?weekReset?.toIso8601String(),
        'progressReset': ?progressReset?.toIso8601String(),
        'plan': plan,
        'foods': foods,
        'eaten': eaten,
        'needs': ?needs,
        if (diet != DietPlan.balanced) 'diet': diet.name,
        if (carbLimit != 20) 'carbLimit': carbLimit,
        if (swaps.isNotEmpty) 'swaps': swaps,
        'fasting': fasting,
        'notes': notes,
        'bars': bars,
        'plates': plates.toList(),
        'rounds': rounds,
        'reportReminder': reportReminder,
        'trainDays': trainDays.toList(),
        'trainAt': trainAt,
      });

  bool import(String raw) {
    try {
      _apply(raw);
    } catch (_) {
      return false;
    }
    save();
    return true;
  }

  void save() {
    _prefs.setString('data', export());
    _remind();
    notifyListeners();
  }

  /// Lagrer en skannet matvare. En vare med samme strekkode erstattes.
  void saveFood(Food f) {
    foods = [...foods.where((x) => x.code != f.code), f]..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    save();
  }

  void removeFood(Food f) {
    foods = [...foods.where((x) => x.code != f.code)];
    save();
  }

  /// Endrer fasten og setter påminnelsene på nytt.
  void changeFasting(void Function(Fasting f) change) {
    change(fasting);
    save();
  }

  /// Setter påminnelsene på nytt når noe de bygger på, er endret.
  void _remind() {
    final now = DateTime.now();
    final list = jsonEncode([
      ...remindersFor(fasting, now),
      if (reportReminder) ...reportReminders(now),
      ...trainReminders(now),
    ]);
    if (list == _reminded) return;
    _reminded = list;
    native('setReminders', list);
  }

  void setReportReminder(bool on) {
    reportReminder = on;
    save();
  }

  void setTraining({Set<int>? days, int? at}) {
    trainDays = days ?? trainDays;
    trainAt = at ?? trainAt;
    save();
  }

  /// Legger til en økt som er ført utenom treningssiden.
  void addWorkout(Workout w) {
    history = [...history, w]..sort((a, b) => a.start.compareTo(b.start));
    save();
  }

  void setNeeds(Needs? n) {
    needs = n;
    diet = n?.diet ?? diet;
    carbLimit = n?.carbLimit ?? carbLimit;
    save();
  }

  void setDiet(DietPlan d, int limit) {
    diet = d;
    carbLimit = limit;
    needs = needs?.withDiet(d).copy(carbLimit: limit);
    save();
  }

  void addEaten(Eaten e) {
    eaten = [...eaten, e];
    save();
  }

  /// Bytter ut [old], eller fjerner den når [e] er null.
  void changeEaten(Eaten old, [Eaten? e]) {
    eaten = [
      for (final x in eaten)
        if (!identical(x, old)) x else ?e
    ];
    save();
  }

  void saveActive() {
    final a = active;
    if (a == null) {
      _prefs.remove('active');
    } else {
      _prefs.setString('active', jsonEncode(a));
    }
    notifyListeners();
  }

  // ---- Økt ----

  /// Fullførte sett fra forrige gang øvelsen ble gjort.
  WorkoutEx? last(String exId) {
    for (final w in history.reversed) {
      for (final e in w.exs) {
        if (e.exId == exId && e.sets.any((s) => s.done)) return e;
      }
    }
    return null;
  }

  /// Vekten fra starttesten brukes i alle programmer mens planen varer.
  /// RYP-vektene hører til ett bestemt antall reps og gjelder bare der.
  (double, int)? planTarget(String exId, {bool inPlan = false}) {
    final p = plan;
    return p == null || p.finished || p.ryp != null && !inPlan || ex(exId).kind != Kind.vekt
        ? null
        : p.target(exId);
  }

  WorkoutEx buildEx(ProgramItem i, {bool plan = false}) {
    final t = planTarget(i.exId, inPlan: plan);
    if (t != null || plan && ex(i.exId).kind == Kind.vekt) {
      // Uten test står vekten tom. Tyngre sett med færre reps fra før skal
      // ikke styre planen.
      final reps = i.reps + (plan ? t?.$2 ?? 0 : 0);
      return WorkoutEx(i.exId, reps, i.rest,
          [
            for (var n = 0; n < i.sets; n++) SetLog(kg: t?.$1, reps: reps),
            // 5 + 12 reps gir 15–20 til sammen.
            if (plan && this.plan!.drops(ex(i.exId)))
              SetLog(
                  kg: t == null ? null : dropWeight(t.$1), reps: 12, drop: true)
          ],
          warmup: plan ? _warmup(ex(i.exId)) : const []);
    }
    final prev = last(i.exId)?.sets.where((s) => s.done && !s.drop).toList() ?? [];
    return WorkoutEx(i.exId, i.reps, i.rest, [
      for (var n = 0; n < i.sets; n++)
        SetLog(
            kg: prev.isEmpty ? null : prev[n < prev.length ? n : prev.length - 1].kg,
            reps: i.reps)
    ]);
  }

  List<SetLog> _warmup(Exercise e, [double share = 1]) => [
        for (final (kg, reps) in plan!.warmup(e))
          SetLog(kg: loadable(kg * share), reps: reps)
      ];

  void setNote(String exId, String text) {
    final t = text.trim();
    t.isEmpty ? notes.remove(exId) : notes[exId] = t;
    save();
  }

  /// Bruker [kg] i neste økt med RYP, og regner resten av runden ut fra det.
  void ease(String exId, double kg) {
    final p = plan!;
    p.weights[exId] = kg / p.ryp!.factor(p.done);
    save();
  }

  /// Foreslår mer vekt når alle settene nådde målet sist.
  double? suggestion(WorkoutEx e) {
    if (ex(e.exId).kind != Kind.vekt) return null;
    final p = last(e.exId);
    if (p == null || p.sets.any((s) => !s.done || (s.reps ?? 0) < e.target)) {
      return null;
    }
    final top = p.sets.map((s) => s.kg ?? 0).reduce((a, b) => a > b ? a : b);
    return top <= 0 ? null : top + kgStep(top);
  }

  void createPlan(List<Program> programs, int perWeek) {
    plan = Plan(
        perWeek,
        [
          for (final p in programs)
            Program(p.id, p.name, [
              for (final i in p.items)
                ex(i.exId).kind == Kind.vekt
                    ? ProgramItem(i.exId, 3, 12, i.rest.clamp(0, 120))
                    : i.copy()
            ])
        ],
        {},
        {});
    weeklyGoal = perWeek;
    save();
  }

  /// Setter opp RYP. Testvekter fra en tidligere runde følger med når de
  /// gjelder samme antall reps.
  void createRyp(Ryp r, [List<ProgramItem>? items]) {
    final old = plan;
    items ??= rypItems(r);
    final keep = old?.ryp?.testReps == r.testReps
        ? {
            for (final i in items) i.exId: ?old!.weights[i.exId],
          }
        : <String, double>{};
    plan = Plan(
        Ryp.perWeek,
        [
          Program('ryp_${r.name}', r.title, [for (final i in items) i.copy()])
        ],
        {...keep},
        {...keep},
        ryp: r);
    weeklyGoal = Ryp.perWeek;
    save();
  }

  /// Neste runde med RYP etter hvileuka. [raise] øker testvektene litt, og
  /// null fjerner dem så man kan teste på nytt.
  void nextRound({required bool? raise}) {
    final p = plan!;
    double up(double kg) => kg + (kg < 20 ? 1 : kg < 80 ? 2.5 : 5);
    final w = {
      if (raise != null)
        for (final e in p.weights.entries)
          e.key: raise ? up(loadable(e.value)) : e.value
    };
    plan = Plan(p.perWeek, p.days, {...w}, w, ryp: p.ryp, round: p.round + 1);
    save();
  }

  /// Tar programmet tilbake til uke 1 uten starttest. Dagene og historikken
  /// beholdes, men en programøkt som er i gang, hører til det gamle løpet.
  void resetPlan() {
    if (active?.plan ?? false) discardWorkout();
    plan = Plan(plan!.perWeek, plan!.days, {}, {}, ryp: plan!.ryp);
    save();
  }

  void setTest(String exId, double? tenRep) {
    final p = plan!;
    if (tenRep == null || tenRep <= 0) {
      p.tests.remove(exId);
      p.setBase(exId, null);
    } else {
      p.tests[exId] = tenRep;
      p.setBase(exId, p.ryp == null ? workingWeight(tenRep) : tenRep);
    }
    save();
  }

  void startPlanWorkout() {
    final p = plan!, d = p.next;
    startWorkout(d.name, d.items, plan: true);
  }

  void startWorkout(String name, List<ProgramItem> items, {bool plan = false}) {
    active = Workout(name, DateTime.now(),
        [for (final i in items) buildEx(i, plan: plan)],
        plan: plan);
    native('askNotifications');
    saveActive();
  }

  /// Lagrer økten og returnerer navn på øvelser med ny rekord.
  List<String> finishWorkout() {
    final w = active!;
    final prs = <String>[];
    final exs = <WorkoutEx>[];
    for (final e in w.exs) {
      final done = e.sets.where((s) => s.done).toList();
      if (done.isEmpty) continue;
      final before = best(e.exId);
      final now = _bestOf(e.exId, done);
      if (before > 0 && now > before + 0.01 && !prs.contains(ex(e.exId).name)) {
        prs.add(ex(e.exId).name);
      }
      exs.add(WorkoutEx(e.exId, e.target, e.rest, done));
    }
    history.add(
        Workout(w.name, w.start, exs, end: DateTime.now(), plan: w.plan));
    final p = plan;
    if (w.plan && p != null && !p.finished) {
      for (final e in w.exs) {
        if (ex(e.exId).kind == Kind.vekt) p.log(e);
      }
      p.done++;
      if (p.finished) {
        p.ended = DateTime.now();
        if (p.ryp != null) rounds.add(Round.of(p, history));
      }
    } else if (p != null && !p.finished) {
      // Vekten kan også settes ned i en vanlig økt som bruker planens vekter.
      for (final e in w.exs) {
        if (e.lowered case final kg?) p.setBase(e.exId, kg);
      }
    }
    active = null;
    stopRest();
    saveActive();
    save();
    return prs;
  }

  /// Bruker [kg] på settene som gjenstår i økta, og lar programmet fortsette
  /// derfra når økta fullføres. Er [kg] vekten programmet satte, angres det.
  void lower(WorkoutEx e, double kg) {
    final planned = planTarget(e.exId, inPlan: active!.plan)?.$1;
    e.lowered = planned != null && kg < planned ? kg : null;
    for (final s in e.sets) {
      if (!s.done) s.kg = s.drop ? dropWeight(kg) : kg;
    }
    // Oppvarmingen følger med ned, men avkryssede sett står.
    if (planned != null && e.warmup.isNotEmpty) {
      final w = _warmup(ex(e.exId), kg / planned);
      for (final (n, s) in e.warmup.indexed) {
        if (!s.done && n < w.length) s.kg = w[n].kg;
      }
    }
    saveActive();
  }

  void discardWorkout() {
    active = null;
    stopRest();
    saveActive();
  }

  // ---- Statistikk ----

  /// Øktene grafer og rekorder bygger på: de som er fullført etter at
  /// framgangen sist ble nullstilt.
  List<Workout> get tracked => switch (progressReset) {
        final r? => history.where((w) => (w.end ?? w.start).isAfter(r)).toList(),
        _ => history,
      };

  /// Starter grafer og rekorder på nytt uten å slette økter, eller angrer det.
  void resetProgress({bool undo = false}) {
    progressReset = undo ? null : DateTime.now();
    save();
  }

  /// Sletter alle fullførte økter, og gir dem tilbake så det kan angres.
  List<Workout> clearHistory() {
    final old = history;
    history = [];
    save();
    return old;
  }

  void restoreHistory(List<Workout> old) {
    history = [...old, ...history]..sort((a, b) => a.start.compareTo(b.start));
    save();
  }

  double _bestOf(String exId, Iterable<SetLog> sets) {
    final k = ex(exId).kind;
    return sets.where((s) => s.done).fold(0.0, (a, s) {
      final v = k == Kind.vekt ? s.e1rm : (s.reps ?? 0).toDouble();
      return v > a ? v : a;
    });
  }

  double best(String exId) =>
      series(exId).fold(0, (a, p) => p.$2 > a ? p.$2 : a);

  /// Beste resultat per økt: estimert 1RM, reps eller sekunder.
  List<(DateTime, double)> series(String exId) {
    final out = <(DateTime, double)>[];
    for (final w in tracked) {
      final v = _bestOf(
          exId, w.exs.where((e) => e.exId == exId).expand((e) => e.sets));
      if (v > 0) out.add((w.start, v));
    }
    return out;
  }

  List<Workout> inWeek(DateTime monday) => history
      .where((w) => weekStart(w.start) == monday)
      .toList();

  /// Øktene som teller mot ukesmålet. Økter fullført før telleren ble
  /// nullstilt, teller ikke i den uka, men blir liggende i historikken.
  List<Workout> counted(DateTime monday) {
    final all = inWeek(monday), r = weekReset;
    if (r == null || weekStart(r) != monday) return all;
    return all.where((w) => (w.end ?? w.start).isAfter(r)).toList();
  }

  /// Nullstiller telleren for denne uka, eller angrer det.
  void resetWeek({bool undo = false}) {
    weekReset = undo ? null : DateTime.now();
    save();
  }

  /// Uker på rad der ukesmålet er nådd. Inneværende uke bryter ikke rekka.
  int get streak {
    var m = weekStart(DateTime.now());
    var n = counted(m).length >= weeklyGoal ? 1 : 0;
    while (true) {
      m = DateTime(m.year, m.month, m.day - 7);
      if (counted(m).length < weeklyGoal) return n;
      n++;
    }
  }

  // ---- Hviletimer ----

  int get restLeft {
    final e = restEnd;
    if (e == null) return 0;
    return (e.difference(DateTime.now()).inMilliseconds / 1000).ceil();
  }

  void startRest(int sec) {
    if (sec <= 0) return stopRest();
    restTotal = sec;
    _setRest(DateTime.now().add(Duration(seconds: sec)));
  }

  void adjustRest(int delta) {
    final e = restEnd;
    if (e == null) return;
    if (restLeft + delta <= 0) return stopRest();
    if (restLeft + delta > restTotal) restTotal = restLeft + delta;
    _setRest(e.add(Duration(seconds: delta)));
  }

  void _setRest(DateTime end) {
    restEnd = end;
    native('scheduleRest', end.millisecondsSinceEpoch);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (restLeft <= 0) {
        _tick?.cancel();
        restEnd = null;
        native('restDone');
      }
      notifyListeners();
    });
    notifyListeners();
  }

  void stopRest() {
    _tick?.cancel();
    if (restEnd != null) native('cancelRest');
    restEnd = null;
    notifyListeners();
  }
}

final store = Store();

// ---- Formatering ----

String num1(double v) {
  final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
  return s.replaceAll('.', ',');
}

String kgFmt(double v) {
  var s = v.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return s.replaceAll('.', ',');
}

String thousands(double v) => v.round().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}\u00A0');

String mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

const _months = [
  'januar', 'februar', 'mars', 'april', 'mai', 'juni', 'juli', //
  'august', 'september', 'oktober', 'november', 'desember'
];
const _days = [
  'mandag', 'tirsdag', 'onsdag', 'torsdag', 'fredag', 'lørdag', 'søndag' //
];
String dayFmt(DateTime d) =>
    '${_days[d.weekday - 1]} ${d.day}. ${_months[d.month - 1]}';
String monthFmt(DateTime d) => '${_months[d.month - 1]} ${d.year}';
String shortDate(DateTime d) =>
    '${d.day}. ${_months[d.month - 1].substring(0, 3)}';
String cap(String s) => s[0].toUpperCase() + s.substring(1);

String setFmt(Exercise e, SetLog s) => switch (e.kind) {
      Kind.vekt => '${kgFmt(s.kg ?? 0)} kg × ${s.reps ?? 0}',
      Kind.kropp => '${s.reps ?? 0} reps',
      Kind.tid => '${s.reps ?? 0} sek',
    };
