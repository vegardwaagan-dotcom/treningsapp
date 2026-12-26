import 'data.dart';

/// Hvor mye en øvelse har bedret seg: vekten i starttesten, og vekten det
/// beste settet i runden tilsier for like mange reps.
class Gain {
  final String exId;
  final double? from;
  final double to;
  const Gain(this.exId, this.from, this.to);
  double? get percent =>
      from == null || from! <= 0 ? null : (to / from! - 1) * 100;
  Map<String, dynamic> toJson() => {'ex': exId, 'from': ?from, 'to': to};
  factory Gain.fromJson(Map<String, dynamic> j) => Gain(
      j['ex'], (j['from'] as num?)?.toDouble(), (j['to'] as num).toDouble());
}

/// Oppsummering av en fullført runde med RYP.
class Round {
  final String title;
  final int round, testReps, sessions, sets, minutes;
  final double volume;
  final DateTime ended;
  final List<Gain> gains;
  const Round(this.title, this.round, this.testReps, this.ended, this.sessions,
      this.sets, this.minutes, this.volume, this.gains);

  /// Regner ut runden [p], som akkurat er fullført, fra historikken.
  factory Round.of(Plan p, List<Workout> history) {
    final end = p.ended ?? DateTime.now(), reps = p.ryp!.testReps;
    final all = history
        .where((w) => w.plan && !w.start.isAfter(end))
        .toList();
    final ws = all.sublist(all.length > p.total ? all.length - p.total : 0);
    final best = <String, double>{};
    for (final e in ws.expand((w) => w.exs)) {
      if (store.ex(e.exId).kind != Kind.vekt) continue;
      for (final s in e.sets.where((s) => s.done && !s.drop)) {
        if (s.e1rm > (best[e.exId] ?? 0)) best[e.exId] = s.e1rm;
      }
    }
    return Round(
        p.title,
        p.round,
        reps,
        end,
        ws.length,
        ws.fold(0, (a, w) => a + w.doneSets.length),
        ws.fold(0, (a, w) => a + w.duration.inMinutes),
        ws.fold(0, (a, w) => a + w.volume),
        [
          for (final e in p.weightExercises)
            if (best[e.id] case final b?)
              Gain(e.id, p.tests[e.id], repWeight(b, reps)),
        ]);
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'round': round,
        'testReps': testReps,
        'ended': ended.toIso8601String(),
        'sessions': sessions,
        'sets': sets,
        'minutes': minutes,
        'volume': volume,
        'gains': gains,
      };
  factory Round.fromJson(Map<String, dynamic> j) => Round(
      j['title'],
      j['round'],
      j['testReps'],
      DateTime.parse(j['ended']),
      j['sessions'],
      j['sets'],
      j['minutes'],
      (j['volume'] as num).toDouble(),
      [for (final g in j['gains']) Gain.fromJson(g)]);
}
