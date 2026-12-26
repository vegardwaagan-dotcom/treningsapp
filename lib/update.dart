import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui.dart';

/// GitHub-lageret appen oppdateres fra, som «eier/navn».
const githubRepo = String.fromEnvironment('REPO', defaultValue: 'vegardwaagan-dotcom/treningsapp');
const _latestUrl = String.fromEnvironment('UPDATE_URL',
    defaultValue: 'https://api.github.com/repos/$githubRepo/releases/latest');

const _channel = MethodChannel('treningsapp/native');

class Release {
  final String version, url;
  final int size;
  const Release(this.version, this.url, this.size);

  /// Leser svaret fra GitHub. Gir null når utgivelsen ikke har en APK.
  static Release? parse(Map<String, dynamic> j) {
    for (final a in j['assets'] as List) {
      if ((a['name'] as String).endsWith('.apk')) {
        return Release((j['tag_name'] as String).replaceFirst('v', ''),
            a['browser_download_url'], a['size']);
      }
    }
    return null;
  }
}

/// Sant når [a] er en nyere versjon enn [b], for eksempel 1.10.0 og 1.9.2.
bool isNewer(String a, String b) {
  List<int> p(String v) =>
      [for (final x in v.split('.')) int.tryParse(x) ?? 0, 0, 0, 0];
  final x = p(a), y = p(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] > y[i];
  }
  return false;
}

class Updater extends ChangeNotifier {
  String current = '';
  Release? available;

  /// Andel lastet ned, eller null når ingenting lastes ned.
  double? progress;

  /// Kaster hvis GitHub ikke svarer.
  Future<void> check() async {
    current = await _channel.invokeMethod<String>('version') ?? '';
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'treningsapp';
    try {
      final res = await (await client.getUrl(Uri.parse(_latestUrl)))
          .close()
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 404) {
        available = null; // Ingen utgivelser ennå.
      } else if (res.statusCode != 200) {
        throw HttpException('Status ${res.statusCode}');
      } else {
        final r = Release.parse(
            jsonDecode(await res.transform(utf8.decoder).join()));
        available = r != null && isNewer(r.version, current) ? r : null;
      }
      notifyListeners();
    } finally {
      client.close(force: true);
    }
  }

  /// Laster ned og åpner Androids installasjonsvindu. Android godtar bare
  /// filen hvis den er signert med samme nøkkel som appen.
  Future<void> install() async {
    final r = available!;
    if (progress != null) return;
    progress = 0;
    notifyListeners();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'treningsapp';
    try {
      final dir = await _channel.invokeMethod<String>('cacheDir');
      final file = File('$dir/oppdatering.apk');
      final res = await (await client.getUrl(Uri.parse(r.url))).close();
      if (res.statusCode != 200) {
        throw HttpException('Status ${res.statusCode}');
      }
      var got = 0;
      final out = file.openWrite();
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 30))) {
          out.add(chunk);
          got += chunk.length;
          final p = got / r.size;
          if (p - progress! >= 0.01) {
            progress = p.clamp(0, 1);
            notifyListeners();
          }
        }
      } finally {
        await out.close();
      }
      if (got != r.size) throw const HttpException('Ufullstendig nedlasting');
      await _channel.invokeMethod('installApk', file.path);
    } finally {
      client.close(force: true);
      progress = null;
      notifyListeners();
    }
  }
}

final updater = Updater();

/// Stille sjekk ved oppstart. Uten nett skjer det ingenting.
Future<void> checkQuietly() async {
  try {
    await updater.check();
  } catch (e) {
    debugPrint('Oppdateringssjekk: $e');
  }
}

Future<void> checkFromMenu(BuildContext context) async {
  toast(context, 'Ser etter oppdatering …');
  String text;
  try {
    await updater.check();
    final r = updater.available;
    text = r == null
        ? 'Du har nyeste versjon (${updater.current}).'
        : 'Versjon ${r.version} er klar. Trykk Oppdater øverst på forsiden.';
  } catch (_) {
    text = 'Fikk ikke kontakt med GitHub. Sjekk nettet og prøv igjen.';
  }
  if (context.mounted) toast(context, text);
}

/// Vises på forsiden når det finnes en ny versjon.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  Future<void> _install(BuildContext context) async {
    try {
      if (await _channel.invokeMethod<bool>('canInstall') != true) {
        if (!context.mounted ||
            !await confirm(
                context,
                'Tillat oppdateringer',
                'Android må få vite at Treningsappen kan installere oppdateringer. '
                    'Slå på tillatelsen på neste side, og gå tilbake hit.',
                'Åpne innstillinger')) {
          return;
        }
        if (await _channel.invokeMethod<bool>('askInstall') != true) return;
      }
      await updater.install();
    } catch (e) {
      debugPrint('Oppdatering: $e');
      if (context.mounted) {
        toast(context, 'Nedlastingen mislyktes. Sjekk nettet og prøv igjen.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updater,
        builder: (context, _) {
          final r = updater.available, p = updater.progress;
          if (r == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Versjon ${r.version} er klar',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          if (p == null)
                            Text(
                                '${(r.size / 1e6).round()} MB. Øktene dine beholdes.',
                                style: mutedText)
                          else ...[
                            Text('Laster ned, ${(p * 100).round()} %',
                                style: mutedText),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                                value: p, backgroundColor: surface2),
                          ],
                        ]),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                      onPressed: p == null ? () => _install(context) : null,
                      child: const Text('Oppdater')),
                ]),
              ),
            ),
          );
        },
      );
}
