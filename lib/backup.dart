import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

/// Lagrer en kopi i mappen brukeren har valgt, når det er lenge nok siden sist.
class Backup extends ChangeNotifier {
  static const intervals = {1: 'Hver dag', 7: 'Hver uke', 30: 'Hver måned'};

  /// Antall kopier som blir liggende i mappen.
  static const kept = 5;

  String? _uri;
  String folder = '';
  int days = 7;
  DateTime? last;
  String? error;
  bool busy = false;

  bool get on => _uri != null;

  Future<void> load() async {
    _uri = last = error = null;
    folder = '';
    days = 7;
    final raw = (await SharedPreferences.getInstance()).getString('kopi');
    try {
      final j = jsonDecode(raw ?? '{}') as Map;
      _uri = j['uri'];
      folder = j['folder'] ?? '';
      days = j['days'] ?? 7;
      last = DateTime.tryParse('${j['last']}');
    } catch (e) {
      debugPrint('Kopi: $e');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
        'kopi',
        jsonEncode({
          'uri': ?_uri,
          'folder': folder,
          'days': days,
          'last': ?last?.toIso8601String(),
        }));
  }

  /// Lar brukeren velge mappe og lagrer den første kopien der.
  Future<void> choose() async {
    try {
      final r = await ask<Map>('pickFolder');
      if (r == null) return;
      _uri = r['uri'];
      folder = r['name'];
      last = null;
      await _save();
      await run();
    } on PlatformException catch (e) {
      debugPrint('Mappe: $e');
      error = 'Mappen kan ikke brukes. Velg en annen.';
      notifyListeners();
    }
  }

  Future<void> setDays(int d) async {
    days = d;
    await _save();
    await runIfDue();
  }

  /// Slår av. Kopiene som er lagret, blir liggende.
  Future<void> turnOff() async {
    _uri = last = error = null;
    await _save();
  }

  bool due(DateTime now) {
    final l = last;
    if (l == null || l.isAfter(now)) return true;
    // Etter dato, så en kopi om kvelden ikke skyver den neste en dag fram.
    return DateTime.utc(now.year, now.month, now.day)
            .difference(DateTime.utc(l.year, l.month, l.day))
            .inDays >=
        days;
  }

  Future<void> runIfDue() async {
    if (on && due(DateTime.now())) await run();
  }

  Future<void> run() async {
    // En tom app skal ikke skyve ut gode kopier når dataene ikke kan leses.
    if (!on || busy || store.unreadable) return;
    busy = true;
    error = null;
    notifyListeners();
    final now = DateTime.now();
    try {
      await ask<void>('writeBackup', {
        'uri': _uri,
        'name': 'Treningsappen-${now.toIso8601String().substring(0, 10)}.json',
        'text': store.export(),
        'keep': kept,
      });
      last = now;
    } on PlatformException catch (e) {
      debugPrint('Kopi: $e');
      error = 'Fikk ikke lagret kopien. Velg mappen på nytt.';
    }
    busy = false;
    await _save();
  }
}

final backup = Backup();
