import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:material_ui/material_ui.dart' show Icons;

import 'data.dart';
import 'interval.dart';

/// Turene man kan ta opp. Navnet på verdien lagres og brukes i Health.kt.
enum TripKind {
  walk('Gåtur', 'I nabolaget eller på jobb', Icons.directions_walk, 4),
  jog('Jogging', 'Rolig tempo', Icons.directions_run, 9),
  run('Løpetur', 'Høyere tempo', Icons.speed, 11),
  hike('Fjelltur', 'I skog og fjell, med høydemeter', Icons.hiking, 6),
  bike('Sykkeltur', 'På vei eller sti', Icons.directions_bike, 25),
  ski('Skitur', 'I løypa eller på fjellet', Icons.nordic_walking, 25);

  final String label, about;
  final IconData icon;

  /// Meter i sekundet. Raskere enn dette er en feil fra GPS-en.
  final double limit;
  const TripKind(this.label, this.about, this.icon, this.limit);

  /// Løpere regner i minutter per kilometer.
  bool get pace => this == jog || this == run;
}

class TripPoint {
  /// Millisekunder siden 1970.
  final int t;
  final double lat, lon;
  final double? alt;

  /// Første punkt etter en pause. Det går ingen strek hit fra det forrige.
  final bool gap;
  const TripPoint(this.t, this.lat, this.lon, {this.alt, this.gap = false});
}

/// Meter mellom to punkter. Nøyaktig nok for alt man går på en dag.
double metersBetween(TripPoint a, TripPoint b) {
  const r = 6371008.8, d = pi / 180;
  final x = (b.lon - a.lon) * d * cos((a.lat + b.lat) / 2 * d);
  final y = (b.lat - a.lat) * d;
  return r * sqrt(x * x + y * y);
}

String kmFmt(double meters) => meters < 995
    ? '${(meters / 10).round() * 10} m'
    : '${(meters / 1000).toStringAsFixed(2).replaceAll('.', ',')} km';

/// Fart på den måten som er vanlig for [kind].
String speedFmt(TripKind kind, double mps) {
  if (kind.pace) {
    if (mps < .5) return '–';
    return '${mmss((1000 / mps).round())} min/km';
  }
  return '${(mps * 3.6).toStringAsFixed(1).replaceAll('.', ',')} km/t';
}

/// «42:10» eller «1:42:10».
String clockFmt(int s) => s < 3600
    ? mmss(s)
    : '${s ~/ 3600}:${(s % 3600 ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// Farten på veien inn til hvert punkt, jevnet ut over omtrent ti sekunder,
/// for GPS-en hopper litt fram og tilbake.
List<double> speedsOf(List<TripPoint> p) {
  const half = 5000;
  final sum = <double>[0], out = List.filled(p.length, 0.0);
  for (var i = 1; i < p.length; i++) {
    sum.add(sum[i - 1] + (p[i].gap ? 0 : metersBetween(p[i - 1], p[i])));
  }
  for (var i = 1; i < p.length; i++) {
    if (p[i].gap) continue;
    final mid = (p[i - 1].t + p[i].t) / 2;
    var a = i - 1, b = i;
    while (!p[a].gap && a > 0 && p[a].t > mid - half) {
      a--;
    }
    while (b + 1 < p.length && !p[b + 1].gap && p[b].t < mid + half) {
      b++;
    }
    final ms = p[b].t - p[a].t;
    if (ms > 0) out[i] = (sum[b] - sum[a]) / (ms / 1000);
  }
  return out;
}

/// En strekning med høyere fart. Går fra punkt [from] til punkt [to].
class Fast {
  final int from, to, seconds;
  final double meters;
  const Fast(this.from, this.to, this.seconds, this.meters);
  double get speed => meters / seconds;
}

/// Finner dragene ved å dele farten i en rolig og en rask gruppe. Holdes
/// omtrent samme fart hele veien, er det ingen raske deler.
List<Fast> fastParts(List<TripPoint> p) {
  final v = speedsOf(p);
  double secs(int i) => p[i].gap ? 0 : (p[i].t - p[i - 1].t) / 1000;
  // Under en halv meter i sekundet står man stille.
  final moving = [
    for (var i = 1; i < p.length; i++)
      if (!p[i].gap && v[i] > .5) i
  ];
  if (moving.length < 6) return const [];
  final sorted = [for (final i in moving) v[i]]..sort();
  var lo = sorted[sorted.length ~/ 10], hi = sorted[sorted.length * 9 ~/ 10];
  // Få, korte drag ligger over den siste tidelen.
  if (hi < lo * 1.3) hi = sorted[sorted.length * 98 ~/ 100];
  var loTime = 0.0, hiTime = 0.0;
  for (var n = 0; n < 20; n++) {
    var loSum = 0.0, hiSum = 0.0;
    loTime = hiTime = 0;
    for (final i in moving) {
      final s = secs(i);
      if (v[i] < (lo + hi) / 2) {
        loSum += v[i] * s;
        loTime += s;
      } else {
        hiSum += v[i] * s;
        hiTime += s;
      }
    }
    if (loTime == 0 || hiTime == 0) return const [];
    lo = loSum / loTime;
    hi = hiSum / hiTime;
  }
  if (hi < lo * 1.3 || hi - lo < .4 || loTime < (loTime + hiTime) * .08) {
    return const [];
  }
  final limit = (lo + hi) / 2;
  final runs = <(int, int)>[];
  for (var i = 1; i < p.length; i++) {
    if (p[i].gap || v[i] < limit) continue;
    final last = runs.lastOrNull;
    // Et kort dropp i farten deler ikke draget i to.
    if (last != null &&
        p[i - 1].t - p[last.$2].t < 5000 &&
        ![for (var k = last.$2 + 1; k <= i; k++) p[k].gap].contains(true)) {
      runs.last = (last.$1, i);
    } else {
      runs.add((i - 1, i));
    }
  }
  return [
    for (final (a, b) in runs)
      if (p[b].t - p[a].t >= 9000)
        Fast(a, b, ((p[b].t - p[a].t) / 1000).round(), lengthOf(p, a, b))
  ];
}

double lengthOf(List<TripPoint> p, [int a = 0, int? b]) {
  var m = 0.0;
  for (var i = a + 1; i <= (b ?? p.length - 1); i++) {
    if (!p[i].gap) m += metersBetween(p[i - 1], p[i]);
  }
  return m;
}

/// Høydemeter opp. Høyden fra GPS-en svinger, så den jevnes ut, og bare
/// stigninger på minst fem meter teller.
double climbOf(List<TripPoint> p) {
  final h = [for (final x in p) ?x.alt];
  if (h.length < 10) return 0;
  var up = 0.0, low = double.nan;
  for (var i = 0; i < h.length; i++) {
    final part = h.sublist(max(0, i - 5), min(h.length, i + 6));
    final v = part.reduce((a, b) => a + b) / part.length;
    if (low.isNaN || v < low) {
      low = v;
    } else if (v - low >= 5) {
      up += v - low;
      low = v;
    }
  }
  return up;
}

/// Ruten som kort tekst: forskjellen fra forrige punkt, på samme måte som
/// Googles «encoded polyline». Omtrent åtte tegn per punkt.
String packTrack(List<TripPoint> p) {
  final out = StringBuffer();
  void put(int v) {
    var n = v < 0 ? ~(v << 1) : v << 1;
    while (n >= 0x20) {
      out.writeCharCode((0x20 | (n & 0x1f)) + 63);
      n >>= 5;
    }
    out.writeCharCode(n + 63);
  }

  var t = 0, lat = 0, lon = 0, alt = 0;
  for (final x in p) {
    final a = x.t ~/ 1000, b = (x.lat * 1e5).round(), c = (x.lon * 1e5).round();
    final d = x.alt?.round() ?? alt;
    put((a - t) * 2 + (x.gap ? 1 : 0));
    put(b - lat);
    put(c - lon);
    put(d - alt);
    (t, lat, lon, alt) = (a, b, c, d);
  }
  return out.toString();
}

List<TripPoint> unpackTrack(String s) {
  var i = 0;
  int take() {
    var shift = 0, n = 0, c = 0;
    do {
      c = s.codeUnitAt(i++) - 63;
      n |= (c & 0x1f) << shift;
      shift += 5;
    } while (c >= 0x20);
    return n.isOdd ? ~(n >> 1) : n >> 1;
  }

  final out = <TripPoint>[];
  var t = 0, lat = 0, lon = 0, alt = 0;
  while (i < s.length) {
    final a = take();
    t += a >> 1;
    lat += take();
    lon += take();
    alt += take();
    out.add(TripPoint(t * 1000, lat / 1e5, lon / 1e5,
        alt: alt.toDouble(), gap: a.isOdd));
  }
  return out;
}

/// Færre punkter til lagring: ett hvert fjerde sekund, og på begge sider av
/// en pause.
List<TripPoint> thinned(List<TripPoint> p) => [
      for (final (i, x) in p.indexed)
        if (i == 0 ||
            i == p.length - 1 ||
            x.gap ||
            p[i + 1].gap ||
            x.t ~/ 4000 != p[i - 1].t ~/ 4000)
          x
    ];

/// En tur som er ferdig.
class Trip {
  final TripKind kind;
  final double meters, climb;

  /// Uten pauser.
  final int seconds;
  final String track;
  Trip(this.kind, this.meters, this.seconds, this.climb, this.track);

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'm': meters.round(),
        's': seconds,
        'up': climb.round(),
        'track': track,
      };
  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
      TripKind.values.asNameMap()[j['kind']] ?? TripKind.walk,
      (j['m'] as num).toDouble(),
      j['s'],
      (j['up'] as num? ?? 0).toDouble(),
      j['track'] ?? '');

  late final points = unpackTrack(track);
  late final fast = fastParts(points);
  double get speed => seconds == 0 ? 0 : meters / seconds;
}

/// Turen som tas opp. Telefonen skriver posisjonene til en fil også når appen
/// er lukket (TripService.kt), og her leses de inn og ryddes.
class Trips extends ChangeNotifier {
  TripKind? kind;
  DateTime? began;
  List<TripPoint> points = [];
  double meters = 0;

  /// Der telefonen sist visste at man var, før GPS-en har svart.
  (double, double)? last;

  /// Når siste posisjon kom, også når den var for unøyaktig til å brukes.
  int? _heard;
  int _read = 0, _idle = 0, _misses = 0;
  int? _pausedAt;
  bool _gap = false, _reading = false;
  Timer? _tick;

  /// Turen som nettopp ble lagret.
  Workout? saved;

  bool get running => kind != null;
  bool get paused => _pausedAt != null;

  /// GPS-en har svart de siste ti sekundene.
  bool get found =>
      _heard != null && points.isNotEmpty &&
      DateTime.now().millisecondsSinceEpoch - _heard! < 10000;

  /// Sekunder uten pauser.
  int seconds([DateTime? now]) {
    if (began == null) return 0;
    final end = _pausedAt ?? (now ?? DateTime.now()).millisecondsSinceEpoch;
    return max(0, (end - began!.millisecondsSinceEpoch - _idle) ~/ 1000);
  }

  /// Farten de siste femten sekundene. Null når man står stille.
  double get speedNow {
    if (points.length < 2 || paused) return 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    var i = points.length - 1, m = 0.0;
    while (i > 0 && !points[i].gap && points[i].t > now - 15000) {
      m += metersBetween(points[i - 1], points[i]);
      i--;
    }
    final ms = now - points[i].t;
    return m == 0 || ms <= 0 ? 0 : m / (ms / 1000);
  }

  void _reset() {
    _tick?.cancel();
    kind = null;
    began = null;
    points = [];
    meters = 0;
    _read = _idle = _misses = 0;
    _pausedAt = _heard = null;
    _gap = false;
  }

  /// Finner igjen en tur som var i gang.
  Future<void> load() async {
    _reset();
    saved = null;
    await refresh();
    if (running) {
      _run();
    } else if (intervals.inTrip && intervals.running) {
      intervals.stop(save: false);
    }
  }

  void _run() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  Future<void> refresh() async {
    if (_reading) return;
    _reading = true;
    try {
      final r = await ask<Map>('tripRead', _read);
      if (r == null) return;
      if (r['last'] case [final num a, final num b]) {
        last = (a.toDouble(), b.toDouble());
      }
      take([for (final l in r['lines'] as List) l as String]);
      // Telefonen kan ha stoppet opptaket for å spare strøm.
      if (running && r['on'] == false && !paused) await native('tripAgain');
    } catch (e) {
      debugPrint('Tur: $e');
    } finally {
      _reading = false;
    }
    notifyListeners();
  }

  /// Leser linjer fra TripService.kt.
  void take(List<String> lines) {
    for (final l in lines) {
      _read++;
      if (l.startsWith('{')) {
        final j = jsonDecode(l) as Map;
        kind = TripKind.values.asNameMap()[j['kind']] ?? TripKind.walk;
        began = DateTime.fromMillisecondsSinceEpoch(j['start']);
        continue;
      }
      final f = l.split(','), t = f.length < 2 ? null : int.tryParse(f[1]);
      // Siste linje kan være kuttet om telefonen gikk tom for strøm.
      if (t == null || began == null) continue;
      switch (f[0]) {
        case 'p':
          _pausedAt ??= t;
        case 'r':
          if (_pausedAt case final p?) _idle += t - p;
          _pausedAt = null;
          _gap = true;
        case 'g':
          _gap = true;
        case 'l' when f.length >= 6:
          _place(t, double.tryParse(f[2]), double.tryParse(f[3]),
              double.tryParse(f[4]), double.tryParse(f[5]));
      }
    }
  }

  void _place(int t, double? lat, double? lon, double? acc, double? alt) {
    if (lat == null || lon == null || paused) return;
    _heard = t;
    if ((acc ?? 99) > 25) return;
    // En posisjon fra før turen begynte.
    if (t < began!.millisecondsSinceEpoch - 2000) return;
    final prev = points.lastOrNull;
    if (prev != null && t <= prev.t) return;
    var gap = points.isEmpty || _gap;
    final x = TripPoint(t, lat, lon, alt: alt, gap: gap);
    if (!gap) {
      final d = metersBetween(prev!, x);
      // Små hopp mens man står stille skal ikke bli til meter.
      if (d < 4) return;
      if (d / ((t - prev.t) / 1000) > kind!.limit) {
        // Kommer det mange på rad, var det det forrige punktet som var feil.
        if (++_misses < 5) return;
        gap = true;
      } else {
        meters += d;
      }
    }
    _misses = 0;
    _gap = false;
    points.add(TripPoint(t, lat, lon, alt: alt, gap: gap));
  }

  /// Spør om å få bruke posisjonen. Svarene står i MainActivity.kt.
  Future<String> allowed() async => await ask<String>('tripAsk') ?? 'ok';

  Future<void> start(TripKind k, {bool clock = false}) async {
    _reset();
    saved = null;
    final now = DateTime.now();
    final head = jsonEncode({
      'kind': k.name,
      'name': k.label,
      'start': now.millisecondsSinceEpoch,
    });
    native('askNotifications');
    await ask<void>('tripStart', head);
    // Står alt i fila, men vises med en gang.
    kind = k;
    began = now;
    if (clock) intervals.start(trip: true);
    _run();
    notifyListeners();
  }

  void _mark(bool pause) {
    // Linja kommer også tilbake fra fila, og gir da ingen endring.
    final now = DateTime.now().millisecondsSinceEpoch;
    if (pause) _pausedAt = now;
    native('tripPause', pause).then((_) => refresh());
    notifyListeners();
  }

  void pause() {
    if (paused) return;
    if (intervals.running && intervals.inTrip && !intervals.paused) {
      intervals.pause();
    }
    _mark(true);
  }

  void resume() {
    if (!paused) return;
    if (intervals.running && intervals.inTrip && intervals.paused) {
      intervals.resume();
    }
    _mark(false);
  }

  Future<void> stop({required bool save}) async {
    await refresh();
    if (!running) return;
    _tick?.cancel();
    if (intervals.running && intervals.inTrip) intervals.stop(save: true);
    if (save) {
      final end = DateTime.fromMillisecondsSinceEpoch(
          _pausedAt ?? DateTime.now().millisecondsSinceEpoch);
      saved = Workout(kind!.label, began!, [],
          end: end,
          intervals: intervals.tripRounds,
          trip: Trip(kind!, meters, seconds(end), climbOf(points),
              packTrack(thinned(points))));
      store.addWorkout(saved!);
    }
    intervals.endTrip();
    _reset();
    // Først når turen er lagret, slettes opptaket.
    await native('tripEnd');
    notifyListeners();
  }
}

final trips = Trips();
