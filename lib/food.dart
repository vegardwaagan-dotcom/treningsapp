import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'food_pic.dart';
import 'glass.dart';
import 'data.dart';
import 'menu.dart' show dishFoods;
import 'scan.dart';
import 'ui.dart';

/// Gruppa for varer brukeren har skannet.
const myFoods = 'Mine varer';

/// Gruppene for varer med merkenavn og for rettene i ukemenyen.
const shopFoods = 'Varer fra butikken';
const dishGroup = 'Matretter';

/// Rent fett har omtrent 900 kcal per 100 g.
const maxKcal = 950;

/// En matvare fra Matvaretabellen eller en skannet vare. Tallene gjelder 100 g.
/// null betyr at verdien er ukjent, ikke at den er 0.
class Food {
  final String name, group, keywords;
  final num? kcal, protein, carbs, fat, fiber, salt;

  /// Mettet fett, sukkerarter og omega-3.
  final num? sat, sugar, omega3;
  final List<(String, num)> portions;

  /// Strekkode og kilde finnes bare på skannede varer.
  final String? code, source;

  /// Adressen til bildet av en skannet vare hos Open Food Facts.
  final String? image;

  /// Bilde i assets/food/ når navnet ikke gir et.
  final String? pic;
  const Food(this.name, this.group,
      {this.kcal,
      this.protein,
      this.carbs,
      this.fat,
      this.fiber,
      this.salt,
      this.sat,
      this.sugar,
      this.omega3,
      this.portions = const [],
      this.keywords = '',
      this.code,
      this.source,
      this.image,
      this.pic});

  factory Food.fromJson(Map<String, dynamic> j) =>
      Food(j['name'] as String, myFoods,
          code: j['code'] as String?,
          source: j['source'] as String?,
          image: j['image'] as String?,
          pic: j['pic'] as String?,
          kcal: j['kcal'] as num?,
          protein: j['protein'] as num?,
          carbs: j['carbs'] as num?,
          fat: j['fat'] as num?,
          fiber: j['fiber'] as num?,
          salt: j['salt'] as num?,
          sat: j['sat'] as num?,
          sugar: j['sugar'] as num?,
          omega3: j['omega3'] as num?,
          portions: [
            for (final p in j['portions'] ?? const []) (p[0] as String, p[1] as num)
          ]);

  Map<String, dynamic> toJson() => {
        'name': name,
        'code': ?code,
        'source': ?source,
        'image': ?image,
        'pic': ?pic,
        'kcal': ?kcal,
        'protein': ?protein,
        'carbs': ?carbs,
        'fat': ?fat,
        'fiber': ?fiber,
        'salt': ?salt,
        'sat': ?sat,
        'sugar': ?sugar,
        'omega3': ?omega3,
        if (portions.isNotEmpty)
          'portions': [
            for (final (name, grams) in portions) [name, grams]
          ],
      };

  /// Har alt filtrene trenger.
  bool get complete =>
      name.isNotEmpty && kcal != null && protein != null && carbs != null;

  bool matches(String query) {
    final text = '$name $group $keywords'.toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'[\s,]+'))
        .every((word) => text.contains(word));
  }
}

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Noe som er spist. Tallene kopieres, så dagboka ikke endrer seg når
/// matvaren rettes eller slettes.
class Eaten {
  final DateTime day;
  final Food food;
  final num grams;
  Eaten(this.day, Food f, this.grams)
      : food = Food(f.name, f.group,
            kcal: f.kcal,
            protein: f.protein,
            carbs: f.carbs,
            fat: f.fat,
            fiber: f.fiber,
            salt: f.salt,
            sat: f.sat,
            sugar: f.sugar,
            omega3: f.omega3,
            image: f.image,
            pic: f.pic);

  factory Eaten.fromJson(Map<String, dynamic> j) => Eaten(
      DateTime.parse(j['day'] as String),
      Food.fromJson(j['food']),
      j['grams'] as num);

  Map<String, dynamic> toJson() => {
        'day': day.toIso8601String().substring(0, 10),
        'grams': grams,
        'food': food,
      };
}

enum Diet {
  lavKalori('Lav kalori', 'høyst 150 kcal'),
  lavKarbo('Lav karbo', 'høyst 5 g karbohydrat'),
  myeKarbo('Mye karbo', 'minst 15 g karbohydrat'),
  myeProtein('Mye protein',
      'minst 10 g protein, og minst en femtedel av kaloriene fra protein');

  final String label, rule;
  const Diet(this.label, this.rule);

  bool test(Food f) {
    final kcal = f.kcal, protein = f.protein, carbs = f.carbs;
    return switch (this) {
      lavKalori => kcal != null && kcal <= 150,
      lavKarbo => carbs != null && carbs <= 5,
      myeKarbo => carbs != null && carbs >= 15,
      myeProtein => kcal != null &&
          protein != null &&
          protein >= 10 &&
          protein * 4 >= kcal * 0.2,
    };
  }
}

/// Slår [d] av eller på. Lav og mye karbo utelukker hverandre.
Set<Diet> toggleDiet(Set<Diet> on, Diet d) {
  if (on.contains(d)) return {...on}..remove(d);
  return {
    ...on,
    d,
  }..remove(switch (d) {
      Diet.lavKarbo => Diet.myeKarbo,
      Diet.myeKarbo => Diet.lavKarbo,
      _ => null,
    });
}

class FoodTable {
  final List<String> groups;
  final List<Food> foods;
  const FoodTable(this.groups, this.foods);

  factory FoodTable.parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final groups = (data['groups'] as List).cast<String>();
    return FoodTable(groups, [
      for (final r in data['foods'] as List)
        Food(r[0] as String, groups[r[1] as int],
            kcal: r[2] as num?,
            protein: r[3] as num?,
            carbs: r[4] as num?,
            fat: r[5] as num?,
            fiber: r[6] as num?,
            salt: r[7] as num?,
            portions: [
              for (final p in r[8] as List) (p[0] as String, p[1] as num)
            ],
            keywords: r[9] as String,
            sat: r[10] as num?,
            sugar: r[11] as num?,
            omega3: r[12] as num?),
    ]);
  }
}

FoodTable? _table;

Future<FoodTable> loadFoods() async {
  if (_table case final t?) return t;
  Future<String> read(String key) async {
    final b = await rootBundle.load(key);
    return utf8.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
  }

  return _table = fullTable(
      await read('assets/mat.json'), await read('assets/varer.json'));
}

/// Matvaretabellen, rettene i ukemenyen og varene fra butikken.
FoodTable fullTable(String foods, String shop) {
  final t = FoodTable.parse(foods);
  return FoodTable([...t.groups, dishGroup, shopFoods],
      [...t.foods, ...dishFoods(t.foods), ...parseShop(shop)]);
}

/// Leser assets/varer.json, som er laget med tool/products.py.
List<Food> parseShop(String json) => [
      for (final r in jsonDecode(json)['foods'] as List)
        Food(r[1] as String, shopFoods,
            code: r[0] as String,
            source: 'Open Food Facts',
            kcal: r[2] as num?,
            protein: r[3] as num?,
            carbs: r[4] as num?,
            fat: r[5] as num?,
            fiber: r[6] as num?,
            salt: r[7] as num?,
            portions: [
              if (r[8] case final num g) ('porsjon', g),
              if (r[12] case final num g) ('hel pakke', g),
            ],
            pic: r[9] as String?,
            sat: r[10] as num?,
            sugar: r[11] as num?),
    ];

/// Varer brukeren har rettet eller skannet, går foran den samme varen i lista.
List<Food> withOwn(List<Food> table) {
  final own = {for (final f in store.foods) f.code};
  return [
    ...store.foods,
    for (final f in table)
      if (f.code == null || !own.contains(f.code)) f
  ];
}

String formatNum(num? v, String unit, {int decimals = 1}) {
  if (v == null) return 'ukjent';
  final s = v.toStringAsFixed(decimals);
  return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s.replaceAll('.', ',')} $unit';
}

String formatKcal(num? v) => formatNum(v, 'kcal', decimals: 0);

class FoodPage extends StatefulWidget {
  const FoodPage({super.key});
  @override
  State<FoodPage> createState() => _FoodPageState();
}

class _FoodPageState extends State<FoodPage> {
  final search = TextEditingController();
  final future = loadFoods();
  Set<Diet> diets = {};
  String? group; // null viser alle

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
        search.clear();
        diets = {};
        group = null;
      });

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    return FutureBuilder(
        future: future,
        initialData: _table,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
                child: Text('Fikk ikke åpnet matvarelista.', style: mutedText));
          }
          final table = snap.data;
          if (table == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return _page(table);
        },
      );
  }

  Widget _page(FoodTable table) {
    final q = search.text.trim();
    // Gruppa forsvinner når den siste skannede varen slettes.
    if (group == myFoods && store.foods.isEmpty) group = null;
    final hits = withOwn(table.foods)
        .where((f) =>
            (group == null || f.group == group) &&
            diets.every((d) => d.test(f)) &&
            f.matches(q))
        .toList();
    return CustomScrollView(
      // Ny nøkkel gir ny liste, så den starter øverst når filteret endres.
      key: ValueKey((diets.map((d) => d.index).join(), group)),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.list(children: [
            const SizedBox(height: 8),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Søk etter matvare',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: q.isEmpty
                    ? IconButton(
                        tooltip: 'Skann',
                        icon: Icon(Icons.qr_code_scanner, color: accent),
                        onPressed: () => scanFood(context))
                    : IconButton(
                        tooltip: 'Tøm søket',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(search.clear)),
                filled: true,
                fillColor: surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final d in Diet.values)
                FilterChip(
                  label: Text(d.label),
                  selected: diets.contains(d),
                  onSelected: (_) =>
                      setState(() => diets = toggleDiet(diets, d)),
                ),
            ]),
            const SizedBox(height: 8),
            Text(
                diets.isEmpty
                    ? 'Velg ett eller flere filtre. Tallene gjelder 100 g.'
                    : 'Per 100 g: ${[
                        for (final d in Diet.values)
                          if (diets.contains(d)) d.rule
                      ].join('; ')}.',
                style: mutedText),
            const SizedBox(height: 12),
            WheelField<String?>(
                label: 'Gruppe',
                options: {
                  null: 'Alle grupper',
                  if (store.foods.isNotEmpty) myFoods: myFoods,
                  for (final g in table.groups) g: g,
                },
                value: group,
                onChanged: (g) => setState(() => group = g)),
            const SizedBox(height: 16),
            Text(hits.length == 1 ? '1 matvare' : '${hits.length} matvarer',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (hits.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    onPressed: _reset, child: const Text('Nullstill filtrene')),
              ),
          ]),
        ),
        SliverList.builder(
          itemCount: hits.length,
          itemBuilder: (context, i) {
            final f = hits[i];
            final tile = Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Tile(child: FoodRow(f,
                  kcal: f.kcal,
                  detail:
                      'Protein ${formatNum(f.protein, 'g')}\nKarbo ${formatNum(f.carbs, 'g')}',
                  onTap: () => showFood(context, f))),
              );
            if (i > 0 && hits[i - 1].group == f.group) return tile;
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(f.group,
                        style: TextStyle(
                            color: muted, fontWeight: FontWeight.w600)),
                  ),
                  tile,
                ]);
          },
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 32 + bottomInset(context)),
            child: Text(
                'Kilder: Matvaretabellen 2026. Mattilsynet, www.matvaretabellen.no (CC BY 4.0). Utvalg av næringsstoffer.\n'
                'Varer fra butikken: Open Food Facts, openfoodfacts.org (ODbL).',
                style: TextStyle(color: muted, fontSize: 14)),
          ),
        ),
      ],
    );
  }
}

/// Tall skrevet med komma eller punktum.
num? parseNum(String s) {
  final n = num.tryParse(s.trim().replaceAll(',', '.'));
  return n == null || !n.isFinite ? null : n;
}

/// Viser matvaren og lar brukeren føre den i dagboka på [day], som er i dag
/// når den mangler. Med [entry] endres noe som alt er ført.
/// Gir true når dagboka ble endret.
Future<bool> showFood(BuildContext context, Food f,
    {DateTime? day, Eaten? entry}) async {
  FocusScope.of(context).unfocus();
  final messenger = ScaffoldMessenger.of(context);
  final text = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: surface,
    useSafeArea: true,
    builder: (_) => _FoodSheet(f, day, entry),
  );
  if (text == null) return false;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  return true;
}

class _FoodSheet extends StatefulWidget {
  final Food f;
  final DateTime? day;
  final Eaten? entry;
  const _FoodSheet(this.f, this.day, this.entry);
  @override
  State<_FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends State<_FoodSheet> {
  late final units = <(String, num)>[('gram', 1), ...widget.f.portions];
  int unit = 0;
  late final amount = TextEditingController(
      text: '${widget.entry?.grams ?? 100}'.replaceAll('.', ','));

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  void _add(num grams) {
    final f = widget.f, old = widget.entry;
    if (old != null) {
      store.changeEaten(old, Eaten(old.day, f, grams));
      Navigator.pop(context, 'Mengden er endret.');
      return;
    }
    final day = widget.day ?? today();
    store.addEaten(Eaten(day, f, grams));
    Navigator.pop(context,
        '${f.name} er ført ${day == today() ? 'i dag' : dayFmt(day)}.');
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.f, entry = widget.entry;
    final n = parseNum(amount.text);
    final grams = n == null ? null : n * units[unit].$2;
    final valid = grams != null && grams > 0 && grams <= 10000;
    num? scaled(num? v) => v == null ? null : v * (valid ? grams : 0) / 100;
    final own = f.code?.startsWith('egen') ?? false;
    final pic = picFor(f);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 32 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (pic != null || f.image != null) ...[
          Center(child: FoodPic(f, size: 190)),
          const SizedBox(height: 14),
        ],
        Text(f.name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        if (entry == null) Text(f.group, style: mutedText),
        const SizedBox(height: 16),
        if (units.length > 1)
          WheelField(
              label: 'Enhet',
              inCard: true,
              options: {
                for (final (i, (name, g)) in units.indexed)
                  i: i == 0 ? name : '$name (${formatNum(g, 'g')})'
              },
              value: unit,
              onChanged: (i) => setState(() {
                    unit = i;
                    amount.text = i == 0 ? '100' : '1';
                  })),
        TextField(
          controller: amount,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: unit == 0 ? 'Mengde i gram' : 'Antall ${units[unit].$1}',
              suffixText: unit == 0 || !valid ? null : formatNum(grams, 'g'),
              errorText: valid ? null : 'Skriv en mengde opptil 10 kg'),
        ),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: valid ? () => _add(grams) : null,
            child: Text(entry == null ? 'Legg til i dagboka' : 'Lagre')),
        if (entry != null)
          TextButton(
              onPressed: () {
                store.changeEaten(entry);
                Navigator.pop(context, '${f.name} er fjernet fra dagboka.');
              },
              child: Text('Fjern fra dagboka',
                  style: TextStyle(color: danger))),
        const SizedBox(height: 8),
        for (final (label, value) in [
          ('Kalorier', formatKcal(scaled(f.kcal))),
          ('Protein', formatNum(scaled(f.protein), 'g')),
          ('Karbohydrat', formatNum(scaled(f.carbs), 'g')),
          if (f.sugar != null) ('Av dette sukker', formatNum(scaled(f.sugar), 'g')),
          ('Fett', formatNum(scaled(f.fat), 'g')),
          if (f.sat != null) ('Av dette mettet fett', formatNum(scaled(f.sat), 'g')),
          if (f.omega3 != null) ('Av dette omega-3', formatNum(scaled(f.omega3), 'g')),
          ('Kostfiber', formatNum(scaled(f.fiber), 'g')),
          ('Salt', formatNum(scaled(f.salt), 'g')),
        ])
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: ShapeDecoration(shape: rowLine),
            child: Row(children: [
              Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 17))),
              Text(value,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      fontFeatures: tabular)),
            ]),
          ),
        const SizedBox(height: 12),
        if (pic != null) ...[
          const SizedBox(height: 12),
          PicCredit([pic], similar: f.pic != null),
        ],
        if (f.code != null) ...[
          const SizedBox(height: 12),
          Text(
              '${f.source == null ? 'Tallene har du lagt inn selv.' : 'Kilde: ${f.source} (ODbL). Tallene er lagt inn av brukere, så sjekk dem mot pakken. For drikke gjelder de 100 ml.${f.image == null ? '' : ' Bildet er også derfra (CC BY-SA).'}'}'
              '${own ? '' : ' Strekkode ${f.code}.'}',
              style: TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            TextButton(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  editFood(nav.context, f, 'Rett tallene etter pakken.',
                      day: widget.day);
                },
                child: const Text('Rediger')),
            if (store.foods.contains(f)) TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  if (await confirm(context, 'Slette varen?',
                      '${f.name} fjernes fra Mine varer.', 'Slett',
                      destructive: true)) {
                    store.removeFood(f);
                    nav.pop();
                  }
                },
                child: Text('Slett', style: TextStyle(color: danger))),
          ]),
        ],
      ]),
    );
  }
}
