import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'data.dart';
import 'food.dart';
import 'ui.dart';

/// Finner varenummeret i innholdet fra en strekkode eller QR-kode.
/// QR-koder på matvarer er ofte nettadresser med nummeret etter /01/
/// (GS1 Digital Link). Gir null når koden ikke er et varenummer.
String? gtinFrom(String raw) {
  final s = raw.trim().replaceAll('\u001d', '');
  final code = RegExp(r'^\d{8}$|^\d{12,14}$').hasMatch(s)
      ? s
      : (RegExp(r'^https?://\S+/01/(\d{8,14})(?=[/?#]|$)').firstMatch(s) ??
              RegExp(r'^\(01\)(\d{14})').firstMatch(s) ??
              RegExp(r'^01(\d{14})').firstMatch(s))
          ?.group(1);
  if (code == null || !_validGtin(code)) return null;
  // Samme vare kan stå med 12, 13 eller 14 sifre.
  final short = code.replaceFirst(RegExp('^0+'), '');
  if (short.isEmpty) return null;
  return short.length <= 8 ? short.padLeft(8, '0') : short.padLeft(13, '0');
}

bool _validGtin(String code) {
  if (!const [8, 12, 13, 14].contains(code.length)) return false;
  var sum = 0;
  for (var i = 0; i < code.length - 1; i++) {
    final fromRight = code.length - 1 - i;
    sum += int.parse(code[i]) * (fromRight.isOdd ? 3 : 1);
  }
  return (10 - sum % 10) % 10 == int.parse(code[code.length - 1]);
}

/// Leser svaret fra Open Food Facts. Verdier som mangler eller er umulige,
/// blir null. Gir null når varen ikke finnes.
Food? parseProduct(String code, Map<String, dynamic> j) {
  final p = j['product'];
  if (p is! Map) return null;
  String text(String key) => p[key] is String ? (p[key] as String).trim() : '';
  final nutrients = p['nutriments'] is Map ? p['nutriments'] as Map : const {};
  num? value(Object? v, num max) {
    final n = v is num ? v : num.tryParse('$v');
    return n == null || !n.isFinite || n < 0 || n > max ? null : n;
  }

  var name = ['product_name_nb', 'product_name_no', 'product_name']
      .map(text)
      .firstWhere((s) => s.isNotEmpty, orElse: () => '');
  final brand = text('brands').split(',').first.trim();
  if (name.isEmpty) {
    name = brand;
  } else if (!name.toLowerCase().contains(brand.toLowerCase())) {
    name = '$name, $brand';
  }
  final sodium = value(nutrients['sodium_100g'], 40);
  final kj = value(nutrients['energy_100g'], 4000);
  final serving = value(p['serving_quantity'], 5000);
  return Food(name, myFoods,
      code: code,
      kcal: value(nutrients['energy-kcal_100g'], maxKcal) ??
          (kj == null ? null : (kj / 4.184).round()),
      protein: value(nutrients['proteins_100g'], 100),
      carbs: value(nutrients['carbohydrates_100g'], 100),
      fat: value(nutrients['fat_100g'], 100),
      fiber: value(nutrients['fiber_100g'], 100),
      salt: value(nutrients['salt_100g'], 100) ??
          (sodium == null ? null : sodium * 2.5),
      sat: value(nutrients['saturated-fat_100g'], 100),
      sugar: value(nutrients['sugars_100g'], 100),
      portions: [if (serving != null && serving > 0) ('porsjon', serving)],
      source: 'Open Food Facts',
      image: _image(p['image_front_small_url']));
}

/// Bildet av varen. Bare fra Open Food Facts selv, og bare kryptert.
String? _image(Object? url) {
  final u = url is String ? Uri.tryParse(url) : null;
  return u != null && u.isScheme('https') && u.host == 'images.openfoodfacts.org'
      ? '$u'
      : null;
}

/// Slår opp varen på nett. Null når den ikke finnes; kaster uten nett.
/// Bare strekkoden sendes. Kan byttes ut i tester.
Future<Food?> Function(String code) lookUp = _lookUp;

Future<Food?> _lookUp(String code) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent = 'food-scanner/1.0';
  try {
    return await () async {
      final req = await client.getUrl(
          Uri.https('world.openfoodfacts.org', '/api/v2/product/$code', {
        'fields': 'product_name,product_name_nb,product_name_no,brands,'
            'serving_quantity,nutriments,image_front_small_url',
      }));
      final res = await req.close();
      if (res.statusCode == 404) {
        await res.drain<void>();
        return null;
      }
      if (res.statusCode != 200) {
        throw HttpException('Status ${res.statusCode}');
      }
      final body = await res.transform(utf8.decoder).join();
      return parseProduct(code, jsonDecode(body) as Map<String, dynamic>);
    }()
        .timeout(const Duration(seconds: 20));
  } finally {
    client.close(force: true);
  }
}

/// Gir true når varen ble ført i dagboka. Det gjelder også de neste to.
Future<bool> scanFood(BuildContext context, {DateTime? day}) async {
  FocusScope.of(context).unfocus();
  final code = await Navigator.push<String>(
      context, MaterialPageRoute(builder: (_) => const ScanPage()));
  return code != null &&
      context.mounted &&
      await openCode(context, code, day: day);
}

/// Viser varen med strekkoden [code]. Ukjente varer fylles inn for hånd.
Future<bool> openCode(BuildContext context, String code,
    {DateTime? day}) async {
  final saved = store.foods.where((f) => f.code == code).firstOrNull;
  if (saved != null) {
    return showFood(context, saved, day: day);
  }
  // Varer som følger med appen, trenger ikke nett.
  final known = (await loadFoods()).foods.where((f) => f.code == code);
  if (!context.mounted) return false;
  if (known.isNotEmpty) return showFood(context, known.first, day: day);
  final nav = Navigator.of(context, rootNavigator: true);
  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 20),
          Expanded(child: Text('Slår opp varen …')),
        ]),
      ),
    ),
  ));
  Food? found;
  var offline = false;
  try {
    found = await lookUp(code);
  } catch (e) {
    debugPrint('Oppslag: $e');
    offline = true;
  }
  nav.pop();
  if (!context.mounted) return false;
  if (offline) {
    final retry = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Fikk ikke slått opp varen'),
        content: const Text(
            'Sjekk nettet og prøv igjen, eller fyll inn tallene fra pakken.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Fyll inn selv')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Prøv igjen')),
        ],
      ),
    );
    if (retry == null || !context.mounted) return false;
    if (retry) return openCode(context, code, day: day);
  }
  if (found != null && found.complete) {
    store.saveFood(found);
    return showFood(context, found, day: day);
  }
  return editFood(
      context,
      found ?? Food('', myFoods, code: code),
      offline
          ? 'Fyll inn tallene fra pakken.'
          : found == null
              ? 'Varen finnes ikke i Open Food Facts. Fyll inn tallene fra pakken, så kjenner appen den igjen neste gang.'
              : 'Noen tall mangler i Open Food Facts. Fyll inn resten fra pakken.',
      day: day);
}

Future<bool> editFood(BuildContext context, Food f, String help,
    {DateTime? day}) async {
  final done = await Navigator.push<Food>(
      context, MaterialPageRoute(builder: (_) => FoodForm(f, help)));
  if (done == null) return false;
  store.saveFood(done);
  return context.mounted && await showFood(context, done, day: day);
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final camera = MobileScannerController(
    cameraResolution: const Size(1280, 720),
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.itf14,
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
    ],
  );
  bool done = false, unknown = false;

  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  void _finish(String code) {
    if (done || !mounted) return;
    done = true;
    HapticFeedback.mediumImpact();
    Navigator.pop(context, code);
  }

  void _detect(BarcodeCapture capture) {
    if (done) return;
    for (final b in capture.barcodes) {
      final code = gtinFrom(b.rawValue ?? '');
      if (code != null) return _finish(code);
    }
    if (capture.barcodes.isNotEmpty && !unknown) {
      setState(() => unknown = true);
    }
  }

  Future<void> _type() async {
    final code = await showDialog<String>(
        context: context, builder: (_) => const _TypeCode());
    if (code != null) _finish(code);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Skann matvare'), actions: [
          ValueListenableBuilder(
            valueListenable: camera,
            builder: (_, s, _) => s.torchState == TorchState.unavailable
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Lys',
                    icon: Icon(s.torchState == TorchState.on
                        ? Icons.flash_on
                        : Icons.flash_off),
                    onPressed: camera.toggleTorch),
          ),
        ]),
        body: Column(children: [
          Expanded(
            child: MobileScanner(
              controller: camera,
              onDetect: _detect,
              tapToFocus: true,
              errorBuilder: (_, e) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                      e.errorCode == MobileScannerErrorCode.permissionDenied
                          ? 'Appen har ikke tilgang til kameraet. Gi tilgang i Android-innstillingene, eller skriv inn strekkoden.'
                          : 'Kameraet kunne ikke startes. Du kan skrive inn strekkoden i stedet.',
                      textAlign: TextAlign.center,
                      style: mutedText),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text(
                    unknown
                        ? 'Denne koden inneholder ikke et varenummer. Prøv strekkoden på pakken.'
                        : 'Hold kameraet over strekkoden eller QR-koden på pakken.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 8),
                TextButton(
                    onPressed: _type,
                    child: const Text('Skriv inn strekkoden')),
              ]),
            ),
          ),
        ]),
      );
}

class _TypeCode extends StatefulWidget {
  const _TypeCode();
  @override
  State<_TypeCode> createState() => _TypeCodeState();
}

class _TypeCodeState extends State<_TypeCode> {
  String text = '';
  bool wrong = false;

  void _ok() {
    final code = gtinFrom(text.replaceAll(' ', ''));
    if (code == null) {
      setState(() => wrong = true);
    } else {
      Navigator.pop(context, code);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Skriv inn strekkoden'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          onChanged: (v) => setState(() {
            text = v;
            wrong = false;
          }),
          onSubmitted: (_) => _ok(),
          decoration: InputDecoration(
              labelText: 'Tallene under strekene',
              errorText: wrong ? 'Tallet stemmer ikke. Sjekk sifrene.' : null),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Avbryt')),
          TextButton(onPressed: _ok, child: const Text('Finn varen')),
        ],
      );
}

class FoodForm extends StatefulWidget {
  final Food f;
  final String help;
  const FoodForm(this.f, this.help, {super.key});
  @override
  State<FoodForm> createState() => _FoodFormState();
}

class _FoodFormState extends State<FoodForm> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.f.name);
  late final values = [
    for (final v in [
      widget.f.kcal,
      widget.f.protein,
      widget.f.carbs,
      widget.f.fat,
      widget.f.fiber,
      widget.f.salt
    ])
      TextEditingController(text: v == null ? '' : '$v'.replaceAll('.', ','))
  ];

  @override
  void dispose() {
    name.dispose();
    for (final v in values) {
      v.dispose();
    }
    super.dispose();
  }

  num? _value(int i) => parseNum(values[i].text);

  void _save() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(
        context,
        Food(name.text.trim(), myFoods,
            code: widget.f.code,
            kcal: _value(0),
            protein: _value(1),
            carbs: _value(2),
            fat: _value(3),
            fiber: _value(4),
            salt: _value(5),
            sat: widget.f.sat,
            sugar: widget.f.sugar,
            omega3: widget.f.omega3,
            portions: widget.f.portions,
            image: widget.f.image,
            pic: widget.f.pic,
            source: widget.f.source == null ? null : 'Open Food Facts, endret av deg'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Matvare')),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.help, style: mutedText),
                  const SizedBox(height: 16),
                  TextFormField(
                      controller: name,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Navn'),
                      validator: (v) => v!.trim().isEmpty ? 'Skriv et navn' : null),
                  const SizedBox(height: 24),
                  const Text('Per 100 g eller 100 ml',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  for (final (i, label) in const [
                    'Kalorier (kcal)',
                    'Protein (g)',
                    'Karbohydrat (g)',
                    'Fett (g), valgfritt',
                    'Kostfiber (g), valgfritt',
                    'Salt (g), valgfritt',
                  ].indexed)
                    TextFormField(
                      controller: values[i],
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction:
                          i < 5 ? TextInputAction.next : TextInputAction.done,
                      decoration: InputDecoration(labelText: label),
                      validator: (v) {
                        if (v!.trim().isEmpty) {
                          return i < 3 ? 'Fyll inn tallet fra pakken' : null;
                        }
                        final n = _value(i), max = i == 0 ? maxKcal : 100;
                        return n == null || n < 0 || n > max
                            ? 'Skriv et tall fra 0 til $max'
                            : null;
                      },
                    ),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _save, child: const Text('Lagre')),
                ]),
          ),
        ),
      );
}
