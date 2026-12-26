import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'scan.dart';
import 'ui.dart';

/// Gruppa for varer brukeren har skannet.
const myFoods = 'Mine varer';

/// Rent fett har omtrent 900 kcal per 100 g.
const maxKcal = 950;

/// En matvare fra Matvaretabellen eller en skannet vare. Tallene gjelder 100 g.
/// null betyr at verdien er ukjent, ikke at den er 0.
class Food {
  final String name, group, keywords;
  final num? kcal, protein, carbs, fat, fiber;
  final List<(String, num)> portions;

  /// Strekkode og kilde finnes bare på skannede varer.
  final String? code, source;
  const Food(this.name, this.group,
      {this.kcal,
      this.protein,
      this.carbs,
      this.fat,
      this.fiber,
      this.portions = const [],
      this.keywords = '',
      this.code,
      this.source});

  factory Food.fromJson(Map<String, dynamic> j) =>
      Food(j['name'] as String, myFoods,
          code: j['code'] as String,
          source: j['source'] as String?,
          kcal: j['kcal'] as num?,
          protein: j['protein'] as num?,
          carbs: j['carbs'] as num?,
          fat: j['fat'] as num?,
          fiber: j['fiber'] as num?,
          portions: [
            for (final p in j['portions'] as List) (p[0] as String, p[1] as num)
          ]);

  Map<String, dynamic> toJson() => {
        'name': name,
        'code': code,
        'source': source,
        'kcal': kcal,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'fiber': fiber,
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
        .split(RegExp(r'\s+'))
        .every((word) => text.contains(word));
  }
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
            portions: [
              for (final p in r[7] as List) (p[0] as String, p[1] as num)
            ],
            keywords: r[8] as String),
    ]);
  }
}

FoodTable? _table;

Future<FoodTable> loadFoods() async {
  if (_table case final t?) return t;
  final b = await rootBundle.load('assets/mat.json');
  return _table = FoodTable.parse(
      utf8.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)));
}

String _num(num? v, String unit, {int decimals = 1}) {
  if (v == null) return 'ukjent';
  final s = v.toStringAsFixed(decimals);
  return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s.replaceAll('.', ',')} $unit';
}

String _kcal(num? v) => _num(v, 'kcal', decimals: 0);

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
            return const Center(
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
    final hits = [...store.foods, ...table.foods]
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
            Heading('Kosthold',
                trailing: FilledButton.icon(
                    onPressed: () => scanFood(context),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Skann'))),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Søk etter matvare',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: q.isEmpty
                    ? null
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
            DropdownMenu<String?>(
              key: ValueKey(group),
              initialSelection: group,
              expandedInsets: EdgeInsets.zero,
              requestFocusOnTap: false,
              label: const Text('Matvaregruppe'),
              onSelected: (g) => setState(() => group = g),
              dropdownMenuEntries: [
                const DropdownMenuEntry(value: null, label: 'Alle grupper'),
                for (final g in [
                  if (store.foods.isNotEmpty) myFoods,
                  ...table.groups
                ])
                  DropdownMenuEntry(value: g, label: g),
              ],
            ),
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
            final tile = ListTile(
              title: Text(f.name),
              subtitle: Text(
                  'Protein ${_num(f.protein, 'g')}, karbo ${_num(f.carbs, 'g')}',
                  style: mutedText),
              trailing: Text(_kcal(f.kcal),
                  style: const TextStyle(fontSize: 14, fontFeatures: tabular)),
              onTap: () => showFood(context, f),
            );
            if (i > 0 && hits[i - 1].group == f.group) return tile;
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(f.group,
                        style: const TextStyle(
                            color: muted, fontWeight: FontWeight.w600)),
                  ),
                  tile,
                ]);
          },
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Text(
                'Kilde: Matvaretabellen 2026. Mattilsynet, www.matvaretabellen.no (CC BY 4.0). Utvalg av næringsstoffer.',
                style: TextStyle(color: muted, fontSize: 12)),
          ),
        ),
      ],
    );
  }
}

void showFood(BuildContext context, Food f) {
  FocusScope.of(context).unfocus();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: surface,
    useSafeArea: true,
    builder: (_) => _FoodSheet(f),
  );
}

class _FoodSheet extends StatefulWidget {
  final Food f;
  const _FoodSheet(this.f);
  @override
  State<_FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends State<_FoodSheet> {
  int selected = 0;

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final amounts = <(String, num)>[('100 g', 100), ...f.portions];
    final grams = amounts[selected].$2;
    num? scaled(num? v) => v == null ? null : v * grams / 100;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(f.name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        Text(f.group, style: mutedText),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (i, (name, g)) in amounts.indexed)
            ChoiceChip(
              label: Text(i == 0 ? name : '$name (${_num(g, 'g')})'),
              showCheckmark: false,
              selected: selected == i,
              onSelected: (_) => setState(() => selected = i),
            ),
        ]),
        const SizedBox(height: 12),
        for (final (label, value) in [
          ('Kalorier', _kcal(scaled(f.kcal))),
          ('Protein', _num(scaled(f.protein), 'g')),
          ('Karbohydrat', _num(scaled(f.carbs), 'g')),
          ('Fett', _num(scaled(f.fat), 'g')),
          ('Kostfiber', _num(scaled(f.fiber), 'g')),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 16))),
              Text(value,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFeatures: tabular)),
            ]),
          ),
        if (f.code != null) ...[
          const SizedBox(height: 8),
          Text(
              f.source == null
                  ? 'Tallene har du lagt inn selv. Strekkode ${f.code}.'
                  : 'Kilde: ${f.source} (ODbL). Tallene er lagt inn av brukere, så sjekk dem mot pakken. For drikke gjelder de 100 ml. Strekkode ${f.code}.',
              style: const TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            TextButton(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  editFood(nav.context, f, 'Rett tallene etter pakken.');
                },
                child: const Text('Rediger')),
            TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  if (await confirm(context, 'Slette varen?',
                      '${f.name} fjernes fra Mine varer.', 'Slett',
                      destructive: true)) {
                    store.removeFood(f);
                    nav.pop();
                  }
                },
                child: const Text('Slett', style: TextStyle(color: danger))),
          ]),
        ],
      ]),
    );
  }
}
