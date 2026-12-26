import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Garmin Connect Personal API. Vekten sender målingene til Garmin Connect
/// over Wi-Fi, og appen henter dem derfra med brukerens egen nøkkel.
/// https://developer.garmin.com/gc-developer-program/personal/
const _base = String.fromEnvironment('GARMIN_URL',
    defaultValue: 'https://personal.connectapi.garmin.com');
const garminKeyPage =
    'https://connect.garmin.com/app/settings/personalApiToken';

const _channel = MethodChannel('treningsapp/native');

/// En måling fra vekten. null betyr at Garmin ikke har verdien.
class Body {
  final DateTime time;
  final double weight; // kg
  final double? bmi, fat, water, muscle, bone, visceral, physique, age;
  const Body(this.time, this.weight,
      {this.bmi,
      this.fat,
      this.water,
      this.muscle,
      this.bone,
      this.visceral,
      this.physique,
      this.age});

  /// Leser en DateWeightDTO fra Garmin. Gir null uten tid eller vekt.
  static Body? parse(Map<String, dynamic> j) {
    double? pos(String key, [double limit = double.infinity]) {
      final v = j[key];
      return v is num && v > 0 && v <= limit ? v.toDouble() : null;
    }

    // Garmin oppgir masse i gram noen steder og kilo andre steder. Ingen har
    // over 500 kg av noe, og ingen beinmasse er under 500 g.
    double? mass(String key) {
      final v = pos(key);
      return v == null ? null : v > 500 ? v / 1000 : v;
    }

    final stamp = pos('timestampGMT');
    final time = stamp != null
        ? DateTime.fromMillisecondsSinceEpoch(stamp.toInt())
        : DateTime.tryParse('${j['calendarDate']}');
    final weight = mass('weight');
    if (time == null || weight == null) return null;
    return Body(time, weight,
        bmi: pos('bmi', 200),
        fat: pos('bodyFat', 100),
        water: pos('bodyWater', 100),
        muscle: mass('muscleMass'),
        bone: mass('boneMass'),
        visceral: pos('visceralFat', 100),
        physique: pos('physiqueRating', 9),
        age: pos('metabolicAge', 130));
  }

  factory Body.fromJson(Map<String, dynamic> j) {
    double? d(String k) => (j[k] as num?)?.toDouble();
    return Body(DateTime.fromMillisecondsSinceEpoch(j['t'] as int), d('kg')!,
        bmi: d('bmi'),
        fat: d('fat'),
        water: d('water'),
        muscle: d('muscle'),
        bone: d('bone'),
        visceral: d('visceral'),
        physique: d('physique'),
        age: d('age'));
  }

  Map<String, dynamic> toJson() => {
        't': time.millisecondsSinceEpoch,
        'kg': weight,
        'bmi': ?bmi,
        'fat': ?fat,
        'water': ?water,
        'muscle': ?muscle,
        'bone': ?bone,
        'visceral': ?visceral,
        'physique': ?physique,
        'age': ?age,
      };
}

/// Garmin godtar ikke nøkkelen.
class BadKey implements Exception {}

class _Status implements Exception {
  final int code;
  _Status(this.code);
  @override
  String toString() => 'Garmin svarte $code';
}

class Garmin extends ChangeNotifier {
  final String base;
  Garmin([this.base = _base]);

  String? _key, _token;
  List<Body> list = []; // eldste først
  DateTime? lastSync;
  bool syncing = false;
  String? error;

  bool get connected => _key != null;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      _key = await _channel.invokeMethod<String>('garminKey');
    } on MissingPluginException {
      // Finnes ikke i tester.
    }
    try {
      final j = jsonDecode(prefs.getString('kropp') ?? '{}') as Map;
      list = [for (final b in j['list'] ?? const []) Body.fromJson(b)];
      lastSync = DateTime.tryParse('${j['sync']}');
    } catch (e) {
      debugPrint('Vektdata: $e'); // hentes på nytt fra Garmin
      list = [];
      lastSync = null;
    }
  }

  Future<void> _save() async => (await SharedPreferences.getInstance())
      .setString('kropp',
          jsonEncode({'list': list, 'sync': lastSync?.toIso8601String()}));

  Future<void> _storeKey(String? key) async {
    _key = key;
    _token = null;
    try {
      await _channel.invokeMethod('setGarminKey', key);
    } on MissingPluginException {
      // Finnes ikke i tester.
    }
  }

  /// Prøver nøkkelen, og lagrer den bare når Garmin godtar den.
  /// Gir en feilmelding, eller null når alt gikk bra.
  Future<String?> connect(String key) async {
    try {
      _token = await _with((c) => _newToken(c, key));
    } catch (e) {
      return _explain(e);
    }
    final token = _token;
    await _storeKey(key);
    _token = token;
    error = null;
    notifyListeners();
    await sync(all: true);
    return null;
  }

  Future<void> disconnect() async {
    await _storeKey(null);
    list = [];
    lastSync = null;
    error = null;
    await _save();
    notifyListeners();
  }

  /// Henter nye målinger hvis det er en stund siden sist.
  Future<void> refresh() async {
    final last = lastSync;
    if (last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 15)) {
      await sync();
    }
  }

  /// Henter nye målinger. Første gang, og med [all], hentes hele historikken.
  Future<void> sync({bool all = false}) async {
    final key = _key;
    if (syncing || key == null) return;
    syncing = true;
    error = null;
    notifyListeners();
    try {
      await _with((c) async {
        final n = DateTime.now();
        final today = DateTime(n.year, n.month, n.day);
        final full = all || list.isEmpty;
        // Litt overlapp, så målinger som er rettet eller slettet blir riktige.
        final from = full
            ? DateTime(2015) // Garmins første vekt kom i 2015.
            : list.last.time.subtract(const Duration(days: 14));
        final got = <Body>[];
        var to = today;
        while (!to.isBefore(from)) {
          // Garmin tillater høyst 364 dager per kall.
          var start = DateTime(to.year, to.month, to.day - 363);
          if (start.isBefore(from)) {
            start = DateTime(from.year, from.month, from.day);
          }
          final part = await _range(c, start, to, key);
          if (_key != key) return; // Frakoblet eller byttet underveis.
          got.addAll(part);
          to = DateTime(start.year, start.month, start.day - 1);
        }
        final cut = DateTime(from.year, from.month, from.day);
        list = [
          if (!full) ...list.where((b) => b.time.isBefore(cut)),
          ...got
        ]..sort((a, b) => a.time.compareTo(b.time));
        lastSync = DateTime.now();
      });
      await _save();
    } catch (e) {
      debugPrint('Garmin: $e');
      if (_key == key) error = _explain(e);
    }
    syncing = false;
    notifyListeners();
  }

  String _explain(Object e) => switch (e) {
        BadKey() =>
          'Garmin godtar ikke nøkkelen. Den er kanskje utløpt eller slettet. Lag en ny og lim den inn.',
        _Status(code: 429) =>
          'Garmin har fått for mange forespørsler. Prøv igjen om en stund.',
        _Status(:final code) => 'Garmin svarte med feil $code. Prøv igjen senere.',
        FormatException() || TypeError() =>
          'Appen forsto ikke svaret fra Garmin. Prøv igjen senere.',
        _ => 'Fikk ikke kontakt med Garmin. Sjekk nettet og prøv igjen.',
      };

  Future<T> _with<T>(Future<T> Function(HttpClient) work) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'body-scale-sync/1.0';
    try {
      return await work(client);
    } finally {
      client.close(force: true);
    }
  }

  Future<(int, String)> _send(HttpClientRequest req, String auth) async {
    req.headers
      ..set(HttpHeaders.authorizationHeader, auth)
      ..set(HttpHeaders.acceptHeader, '*/*');
    // Nøkkelen skal aldri følge med til en annen adresse.
    req.followRedirects = false;
    final res = await req.close().timeout(const Duration(seconds: 30));
    return (
      res.statusCode,
      await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 30))
    );
  }

  Future<String> _newToken(HttpClient c, String key) async {
    final req = await c.postUrl(Uri.parse(
        '$base/personalapitoken-service/personal-api/personal-api-key/token'));
    req.contentLength = 0;
    final (code, body) = await _send(req, 'ApiKey $key');
    if (code == 401 || code == 403) throw BadKey();
    if (code != 200 && code != 201) throw _Status(code);
    return body.trim().replaceAll('"', '');
  }

  Future<List<Body>> _range(
      HttpClient c, DateTime from, DateTime to, String key) async {
    String day(DateTime d) => d.toIso8601String().substring(0, 10);
    final uri =
        Uri.parse('$base/weight-service/weight/all/${day(from)}/${day(to)}');
    for (var attempt = 0;; attempt++) {
      final token = _token ??= await _newToken(c, key);
      final (code, body) = await _send(await c.getUrl(uri), 'Bearer $token');
      if (code == 401 && attempt == 0) {
        _token = null; // Tilgangen varer i et døgn. Hent en ny.
        continue;
      }
      if (code == 401 || code == 403) throw BadKey();
      if (code == 204 || code == 200 && body.trim().isEmpty) return [];
      if (code != 200) throw _Status(code);
      return [
        for (final j in jsonDecode(body) as List)
          ?Body.parse(j as Map<String, dynamic>)
      ];
    }
  }
}

final garmin = Garmin();

Future<void> openWeb(String url) async {
  try {
    await _channel.invokeMethod('openUrl', url);
  } on MissingPluginException {
    // Finnes ikke i tester.
  }
}
