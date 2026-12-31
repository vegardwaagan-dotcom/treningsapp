import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

enum Phase {
  warm('Oppvarming', 'rest'),
  work('Arbeid', 'work'),
  rest('Pause', 'rest'),
  cool('Rolig ned', 'rest');

  final String label;

  /// Lyden når delen begynner. Navnene brukes også i Intervals.kt.
  final String sound;
  const Phase(this.label, this.sound);
}

/// Én del av økta. [round] er draget den hører til, fra 1.
class Leg {
  final Phase phase;
  final int seconds, round;
  const Leg(this.phase, this.seconds, this.round);
}

/// Oppsettet av en intervalløkt. Alle tider er i sekunder.
class IntervalSpec {
  final int warm, rounds, work, rest, cool;
  const IntervalSpec(this.warm, this.rounds, this.work, this.rest, this.cool);

  static const presets = {
    '4 × 4 minutter': IntervalSpec(600, 4, 240, 180, 300),
    '45/15': IntervalSpec(600, 15, 45, 15, 300),
    'Tabata': IntervalSpec(300, 8, 20, 10, 300),
  };

  IntervalSpec copy({int? warm, int? rounds, int? work, int? rest, int? cool}) =>
      IntervalSpec(warm ?? this.warm, rounds ?? this.rounds, work ?? this.work,
          rest ?? this.rest, cool ?? this.cool);

  List<int> get _all => [warm, rounds, work, rest, cool];
  bool same(IntervalSpec o) => listEquals(_all, o._all);

  /// Navnet på oppsettet, eller null når det er eget.
  String? get preset =>
      presets.entries.where((e) => e.value.same(this)).firstOrNull?.key;
  String get name => preset ?? '$rounds × ${secondsFmt(work)}';

  List<Leg> get legs => [
        if (warm > 0) Leg(Phase.warm, warm, 0),
        for (var r = 1; r <= rounds; r++) ...[
          Leg(Phase.work, work, r),
          if (r < rounds && rest > 0) Leg(Phase.rest, rest, r),
        ],
        if (cool > 0) Leg(Phase.cool, cool, rounds),
      ];
  int get total => legs.fold(0, (a, l) => a + l.seconds);

  List<int> toJson() => _all;
  factory IntervalSpec.fromJson(List j) =>
      IntervalSpec(j[0], j[1], j[2], j[3], j[4]);
}

/// «45 sek», «4 min» eller «1 min 30 sek».
String secondsFmt(int s) => s < 60
    ? '$s sek'
    : s % 60 == 0
        ? '${s ~/ 60} min'
        : '${s ~/ 60} min ${s % 60} sek';

/// Klokka. Alt regnes ut fra når økta startet, så den går riktig også når
/// appen har vært lukket.
class Intervals extends ChangeNotifier {
  IntervalSpec spec = IntervalSpec.presets.values.first;

  /// Når økta begynte, og starten klokka regnes fra. Den flyttes av pauser og
  /// av deler man hopper over.
  DateTime? began, _from;
  DateTime? _paused;
  final Set<int> _skipped = {};
  Timer? _tick;
  (int, int)? _heard;
  bool _cut = false;

  /// Klokka går som en del av en tur. Da lagres dragene med turen.
  bool inTrip = false;

  /// Dragene fra klokka i turen som er i gang, når den er ferdig.
  (int, int)? tripRounds;

  /// Økta som nettopp ble lagret.
  Workout? saved;

  bool get running => began != null;
  bool get paused => _paused != null;

  Duration elapsed([DateTime? now]) =>
      (_paused ?? now ?? DateTime.now()).difference(_from!);

  /// Delen som er i gang, og millisekunder som gjenstår av den. Null når økta
  /// er ferdig.
  (int, int)? position([DateTime? now]) {
    var ms = elapsed(now).inMilliseconds;
    for (final (i, l) in spec.legs.indexed) {
      if (ms < l.seconds * 1000) return (i, l.seconds * 1000 - ms);
      ms -= l.seconds * 1000;
    }
    return null;
  }

  /// Drag som er fullført og ikke hoppet over.
  int roundsDone([DateTime? now]) {
    final at = position(now)?.$1 ?? spec.legs.length;
    return [
      for (final (i, l) in spec.legs.indexed)
        if (l.phase == Phase.work && i < at && !_skipped.contains(i)) i
    ].length;
  }

  Future<void> load() async {
    _tick?.cancel();
    began = _from = _paused = saved = null;
    _skipped.clear();
    inTrip = false;
    tripRounds = null;
    spec = IntervalSpec.presets.values.first;
    final raw = (await SharedPreferences.getInstance()).getString('intervall');
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map;
      spec = IntervalSpec.fromJson(j['spec']);
      inTrip = j['inTrip'] ?? false;
      if (j['tripRounds'] case [final int n, final int s]) tripRounds = (n, s);
      _from = DateTime.tryParse('${j['from']}');
      _paused = DateTime.tryParse('${j['paused']}');
      _skipped.addAll([for (final i in j['skipped'] ?? const []) i as int]);
      if (_from != null) began = DateTime.parse(j['began']);
    } catch (e) {
      debugPrint('Intervaller: $e');
      began = _from = _paused = null;
    }
    if (running) _run();
  }

  void _save() {
    SharedPreferences.getInstance().then((p) => p.setString(
        'intervall',
        jsonEncode({
          'spec': spec,
          'began': ?began?.toIso8601String(),
          'from': ?_from?.toIso8601String(),
          'paused': ?_paused?.toIso8601String(),
          'skipped': _skipped.toList(),
          'inTrip': inTrip,
          if (tripRounds case (final n, final s)) 'tripRounds': [n, s],
        })));
    notifyListeners();
  }

  void setup(IntervalSpec s) {
    spec = s;
    saved = null;
    _save();
  }

  void start({bool trip = false}) {
    inTrip = trip;
    tripRounds = null;
    began = _from = DateTime.now();
    _paused = saved = null;
    _skipped.clear();
    native('askNotifications');
    native('sound', spec.legs.first.phase.sound);
    _run();
    _schedule();
    _save();
  }

  /// Turen er lagret eller forkastet.
  void endTrip() {
    if (running && inTrip) stop(save: false);
    if (!inTrip && tripRounds == null) return;
    inTrip = false;
    tripRounds = null;
    _save();
  }

  void pause() {
    _paused = DateTime.now();
    _tick?.cancel();
    _schedule();
    _save();
  }

  void resume() {
    _from = _from!.add(DateTime.now().difference(_paused!));
    _paused = null;
    _run();
    _schedule();
    _save();
  }

  /// Flytter klokka fram, som om [d] hadde gått.
  @visibleForTesting
  void advance(Duration d) => _from = _from!.subtract(d);

  /// Går rett til neste del.
  void skip() {
    final p = position();
    if (p == null) return;
    _skipped.add(p.$1);
    _from = _from!.subtract(Duration(milliseconds: p.$2));
    if (position() == null) {
      _cut = true;
      return _finish();
    }
    _schedule();
    _update();
    _save();
  }

  /// Avslutter før tiden, med eller uten å lagre.
  void stop({required bool save}) => _finish(end: DateTime.now(), save: save);

  void _finish({DateTime? end, bool save = true}) {
    _tick?.cancel();
    // Går tiden ut av seg selv, er det siste varselet på vei. Det skal fram.
    final natural = end == null && !_cut;
    _cut = false;
    // Pausen hører ikke med når økta avsluttes mens klokka står.
    end ??= _from!.add(Duration(seconds: spec.total));
    if (_paused case final p?) end = p;
    final rounds = roundsDone(end);
    if (inTrip) {
      if (rounds > 0) tripRounds = (rounds, spec.work);
    } else if (save && rounds > 0) {
      saved = Workout(spec.name, began!, [],
          end: end, intervals: (rounds, spec.work));
      store.addWorkout(saved!);
    }
    began = _from = _paused = null;
    if (!natural) _schedule();
    _save();
  }

  /// Varsler for byttene som gjenstår, til når appen ikke er framme.
  void _schedule() {
    final list = <Map<String, Object>>[];
    if (running && !paused) {
      var at = _from!;
      final legs = spec.legs, now = DateTime.now();
      for (final (i, l) in legs.indexed) {
        at = at.add(Duration(seconds: l.seconds));
        if (!at.isAfter(now)) continue;
        final next = legs.elementAtOrNull(i + 1);
        list.add({
          'at': at.millisecondsSinceEpoch,
          'sound': next?.phase.sound ?? 'done',
          'title': switch (next?.phase) {
            null => 'Ferdig!',
            Phase.work => 'Drag ${next!.round} av ${spec.rounds}',
            final p => p.label,
          },
          'text': next == null
              ? inTrip
                  ? 'Bra jobba. Turen tas fortsatt opp.'
                  : 'Bra jobba. Økta er lagret.'
              : '${next.phase == Phase.work ? 'Kjør på i' : 'Rolig i'} ${secondsFmt(next.seconds)}',
        });
      }
    }
    native('setIntervals', jsonEncode(list));
  }

  void _run() {
    final p = position();
    if (p == null) return _finish();
    _heard = (p.$1, (p.$2 / 1000).ceil());
    if (paused) return;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) => _update());
  }

  /// Følger klokka og gir lyd ved hvert bytte og de tre siste sekundene.
  void _update() {
    final p = position(), legs = spec.legs;
    if (p == null) {
      native('sound', 'done');
      return _finish();
    }
    final now = (p.$1, (p.$2 / 1000).ceil());
    if (now == _heard) return;
    if (now.$1 != _heard?.$1) {
      native('sound', legs[now.$1].phase.sound);
    } else if (now.$2 <= 3) {
      native('sound', 'tick');
    }
    _heard = now;
    notifyListeners();
  }
}

final intervals = Intervals();
