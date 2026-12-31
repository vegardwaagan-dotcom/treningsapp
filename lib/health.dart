import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'diary.dart';
import 'food.dart';
import 'garmin.dart';
import 'interval.dart';
import 'trip.dart';
import 'ui.dart';

const _channel = MethodChannel('treningsapp/health');

/// Hvordan verdiene i en funksjon regnes sammen.
enum Sum {
  /// Legges sammen per dag, som skritt.
  total,

  /// Enkeltmålinger, som vekt og blodtrykk.
  point,

  /// Økter med start og slutt, som søvn.
  session
}

/// Funksjonene som kan hentes fra Health Connect. Navnene brukes også i
/// Health.kt. [samsung] er funksjonene Samsung oppgir at Samsung Health deler:
/// https://developer.samsung.com/health/blog/en/accessing-samsung-health-data-through-health-connect
enum HealthKind {
  steps('Skritt', '', 'Aktivitet', Icons.directions_walk, Sum.total, true),
  distance('Distanse', 'km', 'Aktivitet', Icons.route, Sum.total, true),
  active('Aktive kalorier', 'kcal', 'Aktivitet',
      Icons.local_fire_department, Sum.total, false),
  total('Kalorier forbrent', 'kcal', 'Aktivitet',
      Icons.local_fire_department_outlined, Sum.total, true),
  floors('Etasjer', '', 'Aktivitet', Icons.stairs, Sum.total, false),
  exercise('Trening', 'min', 'Aktivitet', Icons.fitness_center, Sum.session, true),
  speed('Fart', 'km/t', 'Aktivitet', Icons.speed, Sum.point, true),
  power('Kraft', 'watt', 'Aktivitet', Icons.bolt, Sum.point, true),
  vo2('Kondisjon (VO₂-maks)', 'ml/kg/min', 'Aktivitet', Icons.air, Sum.point,
      true),
  sleep('Søvn', 't', 'Søvn og hjerte', Icons.bedtime, Sum.session, true),
  heart('Puls', 'slag/min', 'Søvn og hjerte', CupertinoIcons.heart_fill,
      Sum.point, true),
  resting('Hvilepuls', 'slag/min', 'Søvn og hjerte', CupertinoIcons.heart,
      Sum.point, false),
  hrv('Pulsvariasjon', 'ms', 'Søvn og hjerte', Icons.timeline, Sum.point, false),
  oxygen('Oksygen i blodet', '%', 'Søvn og hjerte', Icons.bubble_chart,
      Sum.point, true),
  pressure('Blodtrykk', 'mmHg', 'Søvn og hjerte', Icons.favorite_border,
      Sum.point, true),
  breath('Pustefrekvens', 'per min', 'Søvn og hjerte', Icons.waves, Sum.point,
      false),
  weight('Vekt', 'kg', 'Kropp', Icons.monitor_weight_outlined, Sum.point, true),
  fat('Fettprosent', '%', 'Kropp', Icons.percent, Sum.point, true),
  lean('Fettfri masse', 'kg', 'Kropp', Icons.accessibility_new, Sum.point,
      false),
  bodyWater('Kroppsvann', 'kg', 'Kropp', Icons.opacity, Sum.point, false),
  bone('Beinmasse', 'kg', 'Kropp', Icons.straighten, Sum.point, false),
  bmr('Hvileforbrenning', 'kcal/døgn', 'Kropp', Icons.whatshot_outlined,
      Sum.point, false),
  height('Høyde', 'cm', 'Kropp', Icons.height, Sum.point, false),
  temperature('Kroppstemperatur', '°C', 'Kropp', Icons.thermostat, Sum.point,
      false),
  glucose('Blodsukker', 'mmol/l', 'Mat og annet', Icons.water_drop_outlined,
      Sum.point, true),
  food('Kosthold', 'kcal', 'Mat og annet', Icons.restaurant, Sum.total, true),
  water('Vann', 'liter', 'Mat og annet', CupertinoIcons.drop_fill, Sum.total,
      false),
  cycle('Menstruasjon', 'dager', 'Mat og annet', Icons.calendar_month,
      Sum.session, false);

  final String label, unit, group;
  final IconData icon;
  final Sum sum;
  final bool samsung;
  const HealthKind(
      this.label, this.unit, this.group, this.icon, this.sum, this.samsung);

  Color get color => switch (this) {
        food => Area.food,
        water || oxygen || bodyWater => Area.drink,
        sleep || breath => Area.fasting,
        _ when group == 'Aktivitet' => Area.training,
        _ when group == 'Mat og annet' => Area.other,
        _ => Area.weight,
      };

  /// Verdien som vises stort og i grafen.
  String fmt(double v) => switch (this) {
        sleep => hoursFmt(v),
        exercise => minutesFmt(v),
        steps => thousands(v),
        cycle => v == 1 ? '1 dag' : '${num1(v)} $unit',
        distance || water || speed || glucose || bone || temperature =>
          '${num1((v * 10).round() / 10)} $unit',
        weight || fat || lean || bodyWater || vo2 || breath =>
          '${num1((v * 10).round() / 10)} $unit',
        _ => '${thousands(v)} $unit'.trim(),
      };

  static HealthKind? named(Object? name) =>
      values.where((k) => k.name == name).firstOrNull;
}

String hoursFmt(double hours) => minutesFmt(hours * 60);

String minutesFmt(double minutes) {
  final m = minutes.round();
  return m < 60 ? '$m min' : '${m ~/ 60} t ${m % 60} min';
}

/// Det appen kan sende til Health Connect. Navnene brukes også i Health.kt.
enum HealthShare {
  workouts('Treningsøkter', 'Fullførte økter fra appen', Icons.fitness_center,
      Area.training),
  diary('Matdagbok', 'Summen for hver dag', Icons.restaurant, Area.food),
  drink('Drikke', 'Det du fører under Faste', CupertinoIcons.drop_fill,
      Area.drink),
  scale('Garmin-vekten', 'Vekt og fettprosent', Icons.monitor_weight_outlined,
      Area.weight);

  final String label, detail;
  final IconData icon;
  final Color color;
  const HealthShare(this.label, this.detail, this.icon, this.color);

  static HealthShare? named(Object? name) =>
      values.where((k) => k.name == name).firstOrNull;
}

/// En måling, en dagssum eller en økt. Første verdi er den som vises stort.
/// Søvn har også dyp, lett, REM og våken, i timer.
class Reading {
  final DateTime time;
  final DateTime? end;
  final List<double?> v;
  final String? title, source;
  const Reading(this.time, this.v, {this.end, this.title, this.source});

  double get value => v.first!;
  double? at(int i) => i < v.length ? v[i] : null;

  static Reading? parse(Map j) {
    final v = [for (final x in j['v'] as List) (x as num?)?.toDouble()];
    if (v.isEmpty || v.first == null) return null;
    DateTime at(Object ms) => DateTime.fromMillisecondsSinceEpoch(ms as int);
    return Reading(at(j['t']), v,
        end: j['e'] == null ? null : at(j['e']),
        title: j['n'] as String?,
        source: j['s'] as String?);
  }
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Søvn hører til dagen man våkner.
DateTime dayFor(HealthKind k, Reading r) =>
    dayOf(k == HealthKind.sleep ? r.end ?? r.time : r.time);

/// Fjerner søvn som er ført av flere apper. Den lengste beholdes.
List<Reading> withoutOverlap(List<Reading> list) {
  final kept = <Reading>[];
  final longest = [...list]..sort((a, b) =>
      b.end!.difference(b.time).compareTo(a.end!.difference(a.time)));
  for (final r in longest) {
    if (!kept.any((k) => r.time.isBefore(k.end!) && k.time.isBefore(r.end!))) {
      kept.add(r);
    }
  }
  return kept..sort((a, b) => a.time.compareTo(b.time));
}

/// Én verdi per dag, eldste først: summen for økter, ellers snittet.
List<(DateTime, double)> perDay(HealthKind k, List<Reading> list) {
  final days = <DateTime, List<double>>{};
  for (final r in list) {
    (days[dayFor(k, r)] ??= []).add(r.value);
  }
  return [
    for (final MapEntry(key: d, value: v) in days.entries)
      (
        d,
        v.reduce((a, b) => a + b) / (k.sum == Sum.point ? v.length : 1),
      )
  ]..sort((a, b) => a.$1.compareTo(b.$1));
}

/// Det som skal ligge i Health Connect for det brukeren deler. Nøkkelen er
/// «type:id». Bare det som er fra [since] og senere, er med.
Map<String, Map<String, Object?>> outgoing(
    Map<HealthShare, DateTime> since, DateTime now) {
  final out = <String, Map<String, Object?>>{};
  void add(String type, String id, DateTime start, DateTime end,
          Map<String, Object?> more) =>
      out['$type:$id'] = {
        'type': type,
        'id': id,
        'start': start.millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
        ...more
      };
  // Et døgn som ikke er omme, kan ikke slutte fram i tid.
  DateTime endOf(DateTime day) {
    final end = DateTime(day.year, day.month, day.day, 23, 59);
    return end.isBefore(now) ? end : now;
  }

  String key(DateTime d) => d.toIso8601String().substring(0, 10);

  if (since[HealthShare.workouts] case final from?) {
    for (final w in store.history) {
      final end = w.end;
      if (w.start.isBefore(from) || end == null || !end.isAfter(w.start)) {
        continue;
      }
      add('exercise', 'okt-${w.start.millisecondsSinceEpoch}', w.start, end, {
        'title': w.name,
        if (w.intervals != null) 'interval': true,
        'trip': ?w.trip?.kind.name,
        'notes': [
          if (w.trip case final t?) kmFmt(t.meters),
          if (w.intervals case (final n, final s))
            '$n drag på ${secondsFmt(s)}',
          for (final e in w.exs)
            if (e.sets.any((s) => s.done))
              '${store.ex(e.exId).name}: ${[
                for (final s in e.sets)
                  if (s.done) setFmt(store.ex(e.exId), s)
              ].join(', ')}'
        ].join('\n'),
      });
    }
  }
  if (since[HealthShare.diary] case final from?) {
    final days = <DateTime, List<Eaten>>{};
    for (final e in store.eaten) {
      if (!e.day.isBefore(from) && e.day.isBefore(now)) {
        (days[e.day] ??= []).add(e);
      }
    }
    for (final MapEntry(key: day, value: list) in days.entries) {
      double? sum(num? Function(Food) of) =>
          list.every((e) => of(e.food) == null) ? null : sumOf(list, of).$1;
      add('food', 'mat-${key(day)}', day, endOf(day), {
        'kcal': sum((f) => f.kcal),
        'protein': sum((f) => f.protein),
        'carbs': sum((f) => f.carbs),
        'fat': sum((f) => f.fat),
        'fiber': sum((f) => f.fiber),
        'salt': sum((f) => f.salt),
      });
    }
  }
  if (since.containsKey(HealthShare.drink)) {
    final f = store.fasting, day = f.waterDay;
    if (day != null && f.water > 0 && !day.isBefore(since[HealthShare.drink]!)) {
      add('water', 'vann-${key(day)}', day, endOf(day), {'ml': f.water});
    }
  }
  if (since[HealthShare.scale] case final from?) {
    for (final b in garmin.list) {
      if (b.time.isBefore(from)) continue;
      final id = b.time.millisecondsSinceEpoch;
      add('weight', 'vekt-$id', b.time, b.time, {'value': b.weight});
      if (b.fat case final v?) {
        add('fat', 'fett-$id', b.time, b.time, {'value': v});
      }
    }
  }
  return out;
}

/// Kjennetegner innholdet, så bare det som er endret, sendes på nytt.
String _mark(Map<String, Object?> m) => jsonEncode({...m}
  ..remove('id')
  ..remove(m['type'] == 'food' || m['type'] == 'water' ? 'end' : ''));

/// Kobler appen til Health Connect, som Samsung Health synkroniserer med.
class Health extends ChangeNotifier {
  /// «ok», «install» når Health Connect mangler, ellers «none».
  String status = 'none';

  /// Valgte funksjoner, i samme rekkefølge som i [HealthKind].
  Set<HealthKind> kinds = {};

  /// Det som deles, og fra når.
  Map<HealthShare, DateTime> shares = {};

  /// Treningsøkter som sluttet før dette, vises ikke. De ligger fortsatt i
  /// Health, for appen kan ikke slette det andre apper har ført.
  DateTime? exerciseReset;

  Set<HealthKind> canRead = {};
  Set<HealthShare> canWrite = {};

  /// Siste 30 dager. Ligger bare i minnet.
  Map<HealthKind, List<Reading>> data = {};
  DateTime? lastRead, lastWrite;
  bool loading = false;
  String? error;

  /// Det appen har lagt i Health Connect, og kjennetegnet på innholdet.
  Map<String, String> _sent = {};
  Timer? _later;
  Future<void> _queue = Future.value();
  bool _listening = false;

  bool get available => status == 'ok';
  bool get missing =>
      kinds.any((k) => !canRead.contains(k)) ||
      shares.keys.any((s) => !canWrite.contains(s));

  Future<T?> _call<T>(String method, [Object? arg]) async {
    try {
      return await _channel.invokeMethod<T>(method, arg);
    } on MissingPluginException {
      return null; // Finnes ikke i tester.
    }
  }

  Future<void> load() async {
    kinds = {};
    shares = {};
    exerciseReset = null;
    _sent = {};
    data = {};
    lastRead = lastWrite = null;
    error = null;
    _queue = Future.value();
    final raw = (await SharedPreferences.getInstance()).getString('helse');
    try {
      final j = jsonDecode(raw ?? '{}') as Map;
      kinds = {for (final n in j['kinds'] ?? const []) ?HealthKind.named(n)};
      shares = {
        for (final MapEntry(:key, :value) in ((j['shares'] ?? {}) as Map).entries)
          ?HealthShare.named(key): DateTime.parse(value)
      };
      exerciseReset = DateTime.tryParse('${j['exerciseReset']}');
      _sent = Map<String, String>.from(j['sent'] ?? {});
    } catch (e) {
      debugPrint('Helsevalg: $e');
    }
    if (store.unreadable) {
      // Appen startet uten øktene sine. Det som er delt, skal bli stående.
      _sent = {};
      await _save();
    }
    if (!_listening) {
      _listening = true;
      store.addListener(_changed);
      garmin.addListener(_changed);
    }
    status = await _call<String>('status') ?? 'none';
    notifyListeners();
  }

  Future<void> _save() async => (await SharedPreferences.getInstance())
      .setString(
          'helse',
          jsonEncode({
            'kinds': [for (final k in kinds) k.name],
            'shares': {
              for (final MapEntry(:key, :value) in shares.entries)
                key.name: value.toIso8601String()
            },
            'exerciseReset': ?exerciseReset?.toIso8601String(),
            'sent': _sent,
          }));

  Future<void> _granted() async {
    final g = await _call<Map>('granted');
    canRead = {for (final n in g?['read'] ?? const []) ?HealthKind.named(n)};
    canWrite = {for (final n in g?['write'] ?? const []) ?HealthShare.named(n)};
  }

  /// Lagrer valgene og ber om tilgangene som mangler.
  Future<void> choose(Set<HealthKind> read, Set<HealthShare> write) async {
    kinds = {
      for (final k in HealthKind.values)
        if (read.contains(k)) k
    };
    final from = dayOf(DateTime.now());
    shares = {for (final s in write) s: shares[s] ?? from};
    // Det som alt er delt, blir liggende når delingen slås av.
    _sent.removeWhere((k, _) => !_shared(k));
    data.removeWhere((k, _) => !kinds.contains(k));
    await _save();
    notifyListeners();
    await ask();
  }

  /// Starter tellingen av treningsøkter på nytt, eller angrer det.
  Future<void> resetExercise({bool undo = false}) async {
    exerciseReset = undo ? null : DateTime.now();
    if (!undo) data[HealthKind.exercise] = [];
    await _save();
    notifyListeners();
    await refresh(force: true);
  }

  bool _shared(String key) => shares.containsKey(switch (key.split(':').first) {
        'exercise' => HealthShare.workouts,
        'food' => HealthShare.diary,
        'water' => HealthShare.drink,
        _ => HealthShare.scale,
      });

  /// Ber om tilgangene som mangler, og henter data etterpå.
  Future<void> ask() async {
    if (!available) return;
    try {
      await _granted();
      if (missing) {
        await _call<bool>('ask', {
          'read': [for (final k in kinds) k.name],
          'write': [for (final s in shares.keys) s.name],
        });
        await _granted();
      }
    } on PlatformException catch (e) {
      debugPrint('Health Connect: $e');
    }
    notifyListeners();
    await refresh(force: true);
  }

  Future<void> open() => _call<void>('open', status == 'install');

  /// Leser et tidsrom. Gir null når Health Connect ikke svarer.
  Future<(Map<HealthKind, List<Reading>>, Set<HealthKind>)?> read(
      Iterable<HealthKind> which, int days) async {
    final now = DateTime.now();
    final r = await _call<Map>('read', {
      'types': [for (final k in which) k.name],
      'from':
          DateTime(now.year, now.month, now.day - days + 1).millisecondsSinceEpoch,
      'to': now.millisecondsSinceEpoch,
    });
    if (r == null) return null;
    final out = <HealthKind, List<Reading>>{};
    for (final MapEntry(:key, :value) in (r['data'] as Map).entries) {
      final k = HealthKind.named(key);
      if (k == null) continue;
      final list = [for (final x in value as List) ?Reading.parse(x as Map)];
      out[k] = switch ((k, exerciseReset)) {
        (HealthKind.sleep, _) => withoutOverlap(list),
        (HealthKind.exercise, final from?) =>
          list.where((r) => r.end!.isAfter(from)).toList(),
        _ => list,
      };
    }
    return (out, {for (final n in r['failed'] as List) ?HealthKind.named(n)});
  }

  /// Henter siste 30 dager, høyst én gang i minuttet uten [force].
  Future<void> refresh({bool force = false}) async {
    if (loading || kinds.isEmpty && shares.isEmpty) return;
    final last = lastRead;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 1)) {
      return;
    }
    loading = true;
    error = null;
    notifyListeners();
    try {
      // Health Connect kan ha blitt installert eller fjernet siden sist.
      status = await _call<String>('status') ?? 'none';
      if (available) {
        await _granted();
        final r = await read(kinds, 30);
        if (r != null) {
          final (fresh, failed) = r;
          data = {
            for (final k in kinds)
              k: ?fresh[k] ?? (failed.contains(k) ? data[k] : null)
          };
          lastRead = DateTime.now();
          if (failed.isNotEmpty) {
            error =
                'Fikk ikke hentet ${failed.map((k) => k.label.toLowerCase()).join(', ')}. Prøv igjen.';
          }
        }
      }
    } on PlatformException catch (e) {
      debugPrint('Health Connect: $e');
      error = 'Health Connect svarte ikke. Prøv igjen.';
    }
    loading = false;
    notifyListeners();
    unawaited(push());
  }

  /// Venter litt, så en angret sletting ikke rekker å bli sendt.
  void _changed() {
    if (shares.isEmpty || !available || _later != null) return;
    _later = Timer(const Duration(seconds: 12), () {
      _later = null;
      push();
    });
  }

  /// Sender det som er nytt eller endret, og fjerner det som er slettet.
  /// Én sending om gangen, så endringer underveis blir med i den neste.
  Future<void> push() => _queue = _queue.then((_) => _push());

  Future<void> _push() async {
    // Uten lesbare data ville alt sett slettet ut.
    if (shares.isEmpty || !available || store.unreadable) return;
    try {
      final now = DateTime.now();
      final on = {
        for (final MapEntry(:key, :value) in shares.entries)
          if (canWrite.contains(key)) key: value
      };
      final want = outgoing(on, now);
      final marks = {for (final e in want.entries) e.key: _mark(e.value)};
      final changed = [
        for (final e in want.entries)
          if (_sent[e.key] != marks[e.key]) e
      ];
      final water = 'water:vann-${today().toIso8601String().substring(0, 10)}';
      final gone = [
        for (final k in _sent.keys)
          if (!want.containsKey(k))
            if (switch (k.split(':').first) {
              'exercise' => on.containsKey(HealthShare.workouts),
              'food' => on.containsKey(HealthShare.diary),
              // Appen husker bare drikke for i dag. Gamle dager skal stå.
              'water' => on.containsKey(HealthShare.drink) && k == water,
              // Målingene fra vekten slettes ikke når Garmin kobles fra.
              _ => false,
            })
              k
      ];
      if (changed.isNotEmpty || gone.isNotEmpty) {
        await _call<void>('write', {
          'upsert': [for (final e in changed) e.value],
          'delete': [
            for (final k in gone)
              {
                'type': k.split(':').first,
                'id': k.substring(k.indexOf(':') + 1)
              }
          ],
        });
        for (final e in changed) {
          _sent[e.key] = marks[e.key]!;
        }
        gone.forEach(_sent.remove);
        // Delingen kan ha blitt slått av mens det pågikk.
        _sent.removeWhere((k, _) => !_shared(k));
        await _save();
      }
      if (on.isNotEmpty) lastWrite = now;
    } catch (e) {
      debugPrint('Deling til Health Connect: $e');
      error = 'Fikk ikke sendt data til Health Connect. Appen prøver igjen senere.';
    }
    notifyListeners();
  }

  /// Tallene for én treningsøkt.
  Future<Map<String, double>> session(Reading r) async {
    try {
      final m = await _call<Map>('session', {
        'start': r.time.millisecondsSinceEpoch,
        'end': r.end!.millisecondsSinceEpoch,
      });
      return Map<String, double>.from(m ?? {});
    } on PlatformException catch (e) {
      debugPrint('Health Connect: $e');
      return {};
    }
  }
}

final health = Health();
