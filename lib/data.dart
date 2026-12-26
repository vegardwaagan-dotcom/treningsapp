import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  ProgramItem(this.exId, this.sets, this.reps, this.rest);
  ProgramItem copy() => ProgramItem(exId, sets, reps, rest);
  Map<String, dynamic> toJson() =>
      {'ex': exId, 'sets': sets, 'reps': reps, 'rest': rest};
  factory ProgramItem.fromJson(Map<String, dynamic> j) =>
      ProgramItem(j['ex'], j['sets'], j['reps'], j['rest']);
}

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
  SetLog({this.kg, this.reps, this.done = false});
  Map<String, dynamic> toJson() => {'kg': kg, 'reps': reps, 'done': done};
  factory SetLog.fromJson(Map<String, dynamic> j) => SetLog(
      kg: (j['kg'] as num?)?.toDouble(), reps: j['reps'], done: j['done']);

  /// Estimert 1RM (Epley).
  double get e1rm {
    final k = kg ?? 0, r = reps ?? 0;
    if (r <= 0) return 0;
    return r == 1 ? k : k * (1 + r / 30);
  }
}

class WorkoutEx {
  final String exId;
  final int target, rest;
  final List<SetLog> sets;
  WorkoutEx(this.exId, this.target, this.rest, this.sets);
  Map<String, dynamic> toJson() =>
      {'ex': exId, 'target': target, 'rest': rest, 'sets': sets};
  factory WorkoutEx.fromJson(Map<String, dynamic> j) => WorkoutEx(j['ex'],
      j['target'], j['rest'], [for (final s in j['sets']) SetLog.fromJson(s)]);
}

class Workout {
  final String name;
  final DateTime start;
  DateTime? end;
  final List<WorkoutEx> exs;

  /// Hører til 8-ukersprogrammet.
  final bool plan;
  Workout(this.name, this.start, this.exs, {this.end, this.plan = false});
  Map<String, dynamic> toJson() => {
        'name': name,
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'exs': exs,
        'plan': plan,
      };
  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
      j['name'],
      DateTime.parse(j['start']),
      [for (final e in j['exs']) WorkoutEx.fromJson(e)],
      end: j['end'] == null ? null : DateTime.parse(j['end']),
      plan: j['plan'] ?? false);

  Iterable<SetLog> get doneSets =>
      exs.expand((e) => e.sets).where((s) => s.done);
  double get volume =>
      doneSets.fold(0, (a, s) => a + (s.kg ?? 0) * (s.reps ?? 0));
  Duration get duration => (end ?? DateTime.now()).difference(start);
}

/// Minste vektøkning som gir mening: 1 kg for lette vekter, ellers 2,5 kg.
double kgStep(double kg) => kg < 20 ? 1 : 2.5;

/// Arbeidsvekt for 3 × 12: 10-repsvekten minus 15 %, rundet til nærmeste
/// vekt det går an å laste.
double workingWeight(double tenRep) {
  final v = tenRep * 0.85, s = kgStep(v);
  final r = (v / s).round() * s;
  return r > 0 ? r : s;
}

class Plan {
  static const weeks = 8;
  final int perWeek;
  final List<Program> days;
  final Map<String, double> tests; // vekt brukeren klarer maks 10 ganger
  final Map<String, double> weights; // vekt for neste økt
  int done;
  Plan(this.perWeek, this.days, this.tests, this.weights, [this.done = 0]);

  int get total => weeks * perWeek;
  bool get finished => done >= total;
  int get week => done ~/ perWeek + 1;
  Program get next => days[done % days.length];
  List<Exercise> get weightExercises => {
        for (final d in days)
          for (final i in d.items) i.exId
      }.map(store.ex).where((e) => e.kind == Kind.vekt).toList();

  Map<String, dynamic> toJson() => {
        'perWeek': perWeek,
        'days': days,
        'tests': tests,
        'weights': weights,
        'done': done
      };
  static Map<String, double> _kg(Map m) =>
      {for (final e in m.entries) e.key as String: (e.value as num).toDouble()};
  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
      j['perWeek'],
      [for (final d in j['days']) Program.fromJson(d)],
      _kg(j['tests']),
      _kg(j['weights']),
      j['done']);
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

  // Flere øvelser
  Exercise('smithboy', 'Knebøy i Smith-maskin', 'Bein'),
  Exercise('hacksquat', 'Hack squat i maskin', 'Bein'),
  Exercise('manualboy', 'Knebøy med manualer', 'Bein'),
  Exercise('sumoboy', 'Sumoknebøy med manual', 'Bein'),
  Exercise('boksboy', 'Knebøy til benk', 'Bein'),
  Exercise('bredboy', 'Knebøy med bred fotstilling', 'Bein'),
  Exercise('zercher', 'Zercher-knebøy', 'Bein'),
  Exercise('overheadboy', 'Knebøy med stang over hodet', 'Bein'),
  Exercise('splittboy', 'Ettbeins knebøy med stang', 'Bein'),
  Exercise('bulgarsk', 'Bulgarsk utfall', 'Bein'),
  Exercise('utfall_stang', 'Utfall med stang', 'Bein'),
  Exercise('utfall_bak', 'Bakoverutfall med manualer', 'Bein'),
  Exercise('utfall_gaa', 'Gående utfall med manualer', 'Bein'),
  Exercise('utfall_side', 'Sideutfall med stang', 'Bein'),
  Exercise('stepup', 'Step-up med manualer', 'Bein'),
  Exercise('stepup_stang', 'Step-up med stang', 'Bein'),
  Exercise('beinpress_smal', 'Beinpress med smal fotstilling', 'Bein'),
  Exercise('legcurl_ligg', 'Liggende leg curl', 'Bein'),
  Exercise('legcurl_staa', 'Stående leg curl', 'Bein'),
  Exercise('abduktor', 'Abduktormaskin (utover)', 'Bein'),
  Exercise('adduktor', 'Adduktormaskin (innover)', 'Bein'),
  Exercise('setekick', 'Kabelkickback for setet', 'Bein'),
  Exercise('sumomark', 'Sumomarkløft', 'Bein'),
  Exercise('sissy', 'Sissy squat', 'Bein'),
  Exercise('tahev_sitt', 'Sittende tåhev i maskin', 'Bein'),
  Exercise('tahev_stang', 'Tåhev med stang', 'Bein'),
  Exercise('tahev_press', 'Tåhev i beinpress', 'Bein'),
  Exercise('tahev_ett', 'Sittende ettbeins tåhev', 'Bein'),
  Exercise('flutter', 'Flutter kicks på magen', 'Bein', Kind.tid),
  Exercise('veggsitt', 'Sitte mot vegg', 'Bein', Kind.tid),
  Exercise('manualmark', 'Markløft med manualer', 'Rygg'),
  Exercise('smithmark', 'Markløft i Smith-maskin', 'Rygg'),
  Exercise('goodmorning', 'Good morning', 'Rygg'),
  Exercise('tbar', 'T-bar-roing', 'Rygg'),
  Exercise('roing_under', 'Stående roing med undergrep', 'Rygg'),
  Exercise('pendlay', 'Pendlay-roing', 'Rygg'),
  Exercise('manualroing_to', 'Roing med to manualer', 'Rygg'),
  Exercise('maskinroing', 'Roing i maskin', 'Rygg'),
  Exercise('invertert', 'Omvendt roing', 'Rygg', Kind.kropp),
  Exercise('nedtrekk_under', 'Nedtrekk med undergrep', 'Rygg'),
  Exercise('nedtrekk_v', 'Nedtrekk med V-grep', 'Rygg'),
  Exercise('strakpress', 'Nedpress med strake armer', 'Rygg'),
  Exercise('chins', 'Chins med smalt parallellgrep', 'Rygg', Kind.kropp),
  Exercise('pullups_bred', 'Pull-ups med bredt grep', 'Rygg', Kind.kropp),
  Exercise('pullover', 'Pullover med manual', 'Rygg'),
  Exercise('shrugs_manual', 'Shrugs med manualer', 'Rygg'),
  Exercise('shrugs_stang', 'Shrugs med stang', 'Rygg'),
  Exercise('shrugs_kabel', 'Shrugs i kabel', 'Rygg'),
  Exercise('superman', 'Supermann', 'Rygg', Kind.kropp),
  Exercise('rygghev_ball', 'Rygghev på ball', 'Rygg', Kind.kropp),
  Exercise('benk_manual', 'Benkpress med manualer', 'Bryst'),
  Exercise('skrabenk_stang', 'Skråbenk med stang', 'Bryst'),
  Exercise('decline', 'Decline benkpress', 'Bryst'),
  Exercise('decline_manual', 'Decline benkpress med manualer', 'Bryst'),
  Exercise('benk_smith', 'Benkpress i Smith-maskin', 'Bryst'),
  Exercise('benk_bred', 'Benkpress med bredt grep', 'Bryst'),
  Exercise('brystpress', 'Brystpress i maskin', 'Bryst'),
  Exercise('kabelkryss', 'Kabelkryss', 'Bryst'),
  Exercise('flies_skra', 'Flies på skråbenk', 'Bryst'),
  Exercise('flies_kabel', 'Flies i kabel på benk', 'Bryst'),
  Exercise('hammerbenk', 'Skråbenk med hammergrep', 'Bryst'),
  Exercise('pushups_hoy', 'Armhevinger med beina høyt', 'Bryst', Kind.kropp),
  Exercise('pushups_ball', 'Armhevinger på ball', 'Bryst', Kind.kropp),
  Exercise('manualpress', 'Skulderpress med manualer', 'Skuldre'),
  Exercise('maskinpress', 'Skulderpress i maskin', 'Skuldre'),
  Exercise('staapress', 'Stående skulderpress', 'Skuldre'),
  Exercise('ettarmspress', 'Enarms skulderpress med manual', 'Skuldre'),
  Exercise('fronthev', 'Fronthev med manualer', 'Skuldre'),
  Exercise('flies_omvendt', 'Omvendte flies', 'Skuldre'),
  Exercise('flies_bakkabel', 'Omvendte flies i kabel', 'Skuldre'),
  Exercise('flies_bakmaskin', 'Omvendte flies i maskin', 'Skuldre'),
  Exercise('sidehev_kabel', 'Sidehev i kabel', 'Skuldre'),
  Exercise('sidehev_maskin', 'Sidehev i maskin', 'Skuldre'),
  Exercise('opptrekk', 'Stående opptrekk med stang', 'Skuldre'),
  Exercise('opptrekk_manual', 'Stående opptrekk med manualer', 'Skuldre'),
  Exercise('opptrekk_kabel', 'Stående opptrekk i kabel', 'Skuldre'),
  Exercise('stangcurl', 'Bicepscurl med stang', 'Armer'),
  Exercise('ezcurl', 'Bicepscurl med EZ-stang', 'Armer'),
  Exercise('kabelcurl', 'Bicepscurl i kabel', 'Armer'),
  Exercise('taucurl', 'Hammercurl med tau', 'Armer'),
  Exercise('preacher', 'Preacher curl med stang', 'Armer'),
  Exercise('preacher_manual', 'Preacher curl med manual', 'Armer'),
  Exercise('preacher_maskin', 'Preacher curl i maskin', 'Armer'),
  Exercise('konsentrasjon', 'Konsentrasjonscurl', 'Armer'),
  Exercise('skracurl', 'Bicepscurl på skråbenk', 'Armer'),
  Exercise('altcurl', 'Vekselvis bicepscurl', 'Armer'),
  Exercise('sittcurl', 'Sittende bicepscurl', 'Armer'),
  Exercise('spidercurl', 'Spider curl', 'Armer'),
  Exercise('zottman', 'Zottman-curl', 'Armer'),
  Exercise('curl_omvendt', 'Omvendt curl med manualer', 'Armer'),
  Exercise('dragcurl', 'Drag curl', 'Armer'),
  Exercise('smalbenk', 'Smal benkpress', 'Armer'),
  Exercise('triceps_tau', 'Triceps pushdown med tau', 'Armer'),
  Exercise('triceps_under', 'Triceps pushdown med undergrep', 'Armer'),
  Exercise('triceps_over', 'Triceps over hodet med manual', 'Armer'),
  Exercise('triceps_kabel', 'Triceps over hodet i kabel', 'Armer'),
  Exercise('triceps_kick', 'Triceps kickback', 'Armer'),
  Exercise('triceps_maskin', 'Triceps i maskin', 'Armer'),
  Exercise('fransk_manual', 'Fransk press med manualer', 'Armer'),
  Exercise('tatepress', 'Tate press', 'Armer'),
  Exercise('benkdips', 'Benkdips', 'Armer', Kind.kropp),
  Exercise('pushups_smal', 'Smale armhevinger', 'Armer', Kind.kropp),
  Exercise('crunches', 'Crunches', 'Mage', Kind.kropp),
  Exercise('crunch_ball', 'Crunches på ball', 'Mage', Kind.kropp),
  Exercise('crunch_skra', 'Skrå crunches', 'Mage', Kind.kropp),
  Exercise('crunch_decline', 'Crunches på skråbenk', 'Mage', Kind.kropp),
  Exercise('crunch_kabel', 'Kabelcrunch', 'Mage'),
  Exercise('sykkelcrunch', 'Sykkelcrunches', 'Mage', Kind.kropp),
  Exercise('crunch_omvendt', 'Omvendte crunches', 'Mage', Kind.kropp),
  Exercise('beinhev_ligg', 'Liggende beinhev', 'Mage', Kind.kropp),
  Exercise('rollout', 'Utrulling med stang', 'Mage', Kind.kropp),
  Exercise('sideboy', 'Sidebøy med manual', 'Mage'),
  Exercise('ballinntrekk', 'Kneinntrekk på ball', 'Mage', Kind.kropp),
  Exercise('fuglhund', 'Fuglehund', 'Mage', Kind.kropp),
  Exercise('hoyekne', 'Høye kneløft', 'Kondisjon', Kind.tid),
  Exercise('kneboyhopp', 'Knebøyhopp', 'Kondisjon', Kind.kropp),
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
  Workout? active;
  Plan? plan;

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
    weeklyGoal = 3;
    final raw = _prefs.getString('data');
    if (raw != null) {
      try {
        _apply(raw);
      } catch (e) {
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
    programs = p;
    custom = c;
    plan = pl;
    history = h..sort((a, b) => a.start.compareTo(b.start));
    weeklyGoal = g.clamp(1, 7);
  }

  String export() => jsonEncode({
        'v': 2,
        'programs': programs,
        'custom': custom,
        'history': history,
        'goal': weeklyGoal,
        'plan': plan,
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
    notifyListeners();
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

  WorkoutEx buildEx(ProgramItem i) {
    final prev = last(i.exId)?.sets.where((s) => s.done).toList() ?? [];
    return WorkoutEx(i.exId, i.reps, i.rest, [
      for (var n = 0; n < i.sets; n++)
        SetLog(
            kg: prev.isEmpty ? null : prev[n < prev.length ? n : prev.length - 1].kg,
            reps: i.reps)
    ]);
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

  void setTest(String exId, double? tenRep) {
    final p = plan!;
    if (tenRep == null || tenRep <= 0) {
      p.tests.remove(exId);
      p.weights.remove(exId);
    } else {
      p.tests[exId] = tenRep;
      p.weights[exId] = workingWeight(tenRep);
    }
    save();
  }

  void startPlanWorkout() {
    final p = plan!, d = p.next;
    startWorkout(d.name, d.items, plan: true);
    for (final e in active!.exs) {
      if (ex(e.exId).kind != Kind.vekt) continue;
      // Vekten følger testen, ikke tyngre sett med færre reps fra før.
      for (final s in e.sets) {
        s.kg = p.weights[e.exId];
      }
    }
    saveActive();
  }

  void startWorkout(String name, List<ProgramItem> items, {bool plan = false}) {
    active = Workout(name, DateTime.now(), [for (final i in items) buildEx(i)],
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
      p.done++;
      for (final e in exs) {
        if (ex(e.exId).kind == Kind.vekt) {
          p.weights[e.exId] =
              e.sets.map((s) => s.kg ?? 0).reduce((a, b) => a > b ? a : b);
        }
      }
    }
    active = null;
    stopRest();
    saveActive();
    save();
    return prs;
  }

  void discardWorkout() {
    active = null;
    stopRest();
    saveActive();
  }

  // ---- Statistikk ----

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
    for (final w in history) {
      final v = _bestOf(
          exId, w.exs.where((e) => e.exId == exId).expand((e) => e.sets));
      if (v > 0) out.add((w.start, v));
    }
    return out;
  }

  List<Workout> inWeek(DateTime monday) => history
      .where((w) => weekStart(w.start) == monday)
      .toList();

  /// Uker på rad der ukesmålet er nådd. Inneværende uke bryter ikke rekka.
  int get streak {
    var m = weekStart(DateTime.now());
    var n = inWeek(m).length >= weeklyGoal ? 1 : 0;
    while (true) {
      m = DateTime(m.year, m.month, m.day - 7);
      if (inWeek(m).length < weeklyGoal) return n;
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
