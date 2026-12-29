import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'food.dart';
import 'food_pic.dart';
import 'glass.dart';
import 'menu.dart';
import 'ui.dart';

/// Filtrene for næring. Grensene gjelder en hel porsjon.
enum Nutrition {
  lowKcal('Kalorifattig', 'høyst 450 kcal'),
  lowCarb('Lavkarbo', 'høyst 20 g karbohydrat'),
  lowFat('Lite fett', 'høyst 12 g fett'),
  protein('Mye protein', 'minst 35 g protein'),
  fiber('Mye fiber', 'minst 10 g fiber'),
  highCarb('Mye karbo', 'minst 60 g karbohydrat'),
  lowSat('Lite mettet fett', 'høyst 4 g mettet fett'),
  lowSugar('Lite sukker', 'høyst 8 g sukker'),
  lowSalt('Lite salt', 'høyst 1 g salt'),
  omega3('Mye omega-3', 'minst 1 g omega-3');

  final String label, rule;
  const Nutrition(this.label, this.rule);

  bool test(Meal m) => switch (this) {
        lowKcal => m.kcal <= 450,
        lowCarb => m.carbs <= 20,
        lowFat => m.fat <= 12,
        protein => m.protein >= 35,
        fiber => m.fiber >= 10,
        highCarb => m.carbs >= 60,
        lowSat => m.sat <= 4,
        lowSugar => m.sugar <= 8,
        lowSalt => m.salt <= 1,
        omega3 => m.omega3 >= 1,
      };

  /// Lav og mye karbo kan ikke være på samtidig.
  Set<Nutrition> toggle(Set<Nutrition> on) => on.contains(this)
      ? ({...on}..remove(this))
      : ({...on, this}
        ..remove(switch (this) {
          lowCarb => highCarb,
          highCarb => lowCarb,
          _ => null,
        }));
}

enum DinnerKind {
  all('Alle middager'),
  fish('Fisk og skalldyr'),
  poultry('Kylling og kalkun'),
  meat('Kjøtt'),
  vegetarian('Vegetar'),
  vegan('Vegan');

  final String label;
  const DinnerKind(this.label);

  bool test(Meal m) {
    bool any(String group) => m.servings.any((s) => s.food.group == group);
    final fish = any('Fisk og skalldyr');
    final flesh = any('Kjøtt og fjørfe') ||
        m.servings.any((s) => s.part.food.startsWith(_meatMeals));
    final bird = m.servings.any((s) => s.part.food.contains(_birds));
    return switch (this) {
      all => true,
      DinnerKind.fish => fish,
      poultry => bird,
      meat => flesh && !bird,
      vegetarian => !fish && !flesh,
      vegan => !fish &&
          !flesh &&
          !any('Meieriprodukter') &&
          !any('Egg') &&
          !m.servings.any((s) => s.part.food.contains(_animal)),
    };
  }
}

/// Ferdige retter ligger i en egen gruppe i Matvaretabellen.
final _meatMeals = RegExp('Pizza, skinke|Lasagne, med kjøtt|Brun saus');
final _birds = RegExp('^(Kylling|Kalkun|Høne)|kylling');
final _animal = RegExp('^Smør|Vegetarlasagne|ost, ravioli|Hvit saus|'
    'Potetmos|Sandefjordsmør|Majones|^Pesto|[Hh]onning');

enum DinnerSort {
  name('Navn'),
  kcal('Færrest kalorier'),
  protein('Mest protein'),
  carbs('Minst karbohydrat'),
  fat('Minst fett'),
  fiber('Mest fiber');

  final String label;
  const DinnerSort(this.label);

  num key(Meal m) => switch (this) {
        name => 0,
        kcal => m.kcal,
        protein => -m.protein,
        carbs => m.carbs,
        fat => m.fat,
        fiber => -m.fiber,
      };
}

/// Alle middagene i en vanlig porsjon, i alfabetisk rekkefølge.
List<Meal> dinners(Map<String, Food> foods) => [
      for (final d in allDishes)
        if (d.slot == Slot.dinner) plain(d, foods)
    ];

String _g(double v) => '${num1((v * 10).round() / 10)} g';

class DinnersPage extends StatefulWidget {
  const DinnersPage({super.key});
  @override
  State<DinnersPage> createState() => _DinnersPageState();
}

class _DinnersPageState extends State<DinnersPage> {
  final search = TextEditingController();
  final future = loadFoods();
  Set<Nutrition> on = {};
  DinnerKind kind = DinnerKind.all;
  DinnerSort sort = DinnerSort.name;
  Map<String, Food> foods = const {};
  List<Meal>? all;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
        search.clear();
        on = {};
        kind = DinnerKind.all;
      });

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    return FutureBuilder(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
              child: Text('Fikk ikke hentet middagene.', style: mutedText));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (all == null) {
          foods = {for (final f in snap.data!.foods) f.name: f};
          all = dinners(foods);
        }
        return _page(all!);
      },
    );
  }

  Widget _page(List<Meal> all) {
    final q = search.text.trim().toLowerCase();
    final words = q.split(RegExp(r'[\s,]+'));
    final hits = [
      for (final m in all)
        if (kind.test(m) &&
            on.every((n) => n.test(m)) &&
            words.every(
                '${m.dish.name} ${m.dish.parts.map((p) => p.label).join(' ')}'
                    .toLowerCase()
                    .contains))
          m
    ];
    if (sort != DinnerSort.name) {
      hits.sort((a, b) => sort.key(a).compareTo(sort.key(b)));
    }
    return ListView.builder(
      key: ValueKey((on.map((n) => n.index).join('-'), kind, sort)),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + bottomInset(context)),
      itemCount: hits.length + 1,
      itemBuilder: (context, i) =>
          i == 0 ? _filters(hits.length) : _card(hits[i - 1]),
    );
  }

  Widget _filters(int count) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            hintText: 'Søk etter middag',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: search.text.isEmpty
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
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final n in Nutrition.values)
            FilterChip(
              label: Text(n.label, style: const TextStyle(fontSize: 16)),
              selected: on.contains(n),
              onSelected: (_) => setState(() => on = n.toggle(on)),
            ),
        ]),
        const SizedBox(height: 8),
        Text(
            on.isEmpty
                ? 'Velg ett eller flere filtre. Tallene gjelder en vanlig porsjon.'
                : 'Per porsjon: ${[
                    for (final n in Nutrition.values)
                      if (on.contains(n)) n.rule
                  ].join('; ')}.',
            style: mutedText),
        const SizedBox(height: 12),
        WheelField<DinnerKind>(
            label: 'Type',
            options: {for (final k in DinnerKind.values) k: k.label},
            value: kind,
            onChanged: (k) => setState(() => kind = k)),
        const SizedBox(height: 10),
        WheelField<DinnerSort>(
            label: 'Sorter etter',
            options: {for (final s in DinnerSort.values) s: s.label},
            value: sort,
            onChanged: (s) => setState(() => sort = s)),
        const SizedBox(height: 16),
        Text(count == 1 ? '1 middag' : '$count middager',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        if (count == 0) ...[
          const SizedBox(height: 8),
          Text('Ingen middager passer til alt du har valgt.', style: mutedText),
          TextButton(
              onPressed: _reset, child: const Text('Nullstill filtrene')),
        ],
        const SizedBox(height: 12),
      ]);

  Widget _card(Meal m) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => DinnerPage(m.dish, foods))),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DishPic(m.dish),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.dish.name,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text('${m.kcal.round()} kcal',
                              style: TextStyle(
                                  color: accent,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          for (final (label, v) in [
                            ('Protein', m.protein),
                            ('Karbohydrat', m.carbs),
                            ('Fett', m.fat),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text('$label ${v.round()} g',
                                  style: const TextStyle(
                                      fontSize: 17, fontFeatures: tabular)),
                            ),
                        ]),
                  ),
                ]),
          ),
        ),
      );
}

/// Én middag: næringsinnholdet, det man trenger, og hvordan den lages.
class DinnerPage extends StatefulWidget {
  final Dish dish;
  final Map<String, Food> foods;
  const DinnerPage(this.dish, this.foods, {super.key});
  @override
  State<DinnerPage> createState() => _DinnerPageState();
}

class _DinnerPageState extends State<DinnerPage> {
  double portions = 1;

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final d = widget.dish;
    final m = plain(d, widget.foods, portions);
    final own = dishPicOf(d);
    return Scaffold(
      appBar: AppBar(title: const Text('Middag')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: DishPic(d, height: 230)),
          const SizedBox(height: 14),
          Text(d.name,
              style:
                  const TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          WheelField<double>(
              label: 'Mengde',
              options: {
                .5: 'En halv porsjon',
                1: '1 porsjon',
                1.5: 'En og en halv porsjon',
                2: '2 porsjoner',
                3: '3 porsjoner',
                4: '4 porsjoner',
              },
              value: portions,
              onChanged: (v) => setState(() => portions = v)),
          const Heading('Næringsinnhold'),
          Group(children: [
            for (final (label, value) in [
              ('Kalorier', '${thousands(m.kcal.roundToDouble())} kcal'),
              ('Protein', _g(m.protein)),
              ('Karbohydrat', _g(m.carbs)),
              ('Av dette sukker', _g(m.sugar)),
              ('Fett', _g(m.fat)),
              ('Av dette mettet fett', _g(m.sat)),
              ('Av dette omega-3', _g(m.omega3)),
              ('Kostfiber', _g(m.fiber)),
              ('Salt', _g(m.salt)),
            ])
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(children: [
                  Expanded(
                      child:
                          Text(label, style: const TextStyle(fontSize: 17))),
                  const SizedBox(width: 12),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          fontFeatures: tabular)),
                ]),
              ),
          ]),
          const SizedBox(height: 8),
          Text('Salt du har i selv under matlagingen, kommer i tillegg.',
              style: mutedText),
          const Heading('Dette trenger du'),
          Group(indent: 88, children: [
            for (final s in m.servings)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  FoodPic(s.food),
                  const SizedBox(width: 14),
                  Expanded(
                      child:
                          Text(s.text, style: const TextStyle(fontSize: 18))),
                ]),
              ),
          ]),
          const SizedBox(height: 8),
          Text('Kjøtt, fisk, ris, pasta og poteter er veid ferdig tilberedt.',
              style: mutedText),
          const Heading('Slik gjør du'),
          Text(d.how, style: const TextStyle(fontSize: 18, height: 1.45)),
          const SizedBox(height: 24),
          FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: () {
                for (final s in m.servings) {
                  store.addEaten(Eaten(today(), s.food, s.grams));
                }
                toast(context, '${d.name} er lagt i dagboka');
                Navigator.pop(context);
              },
              icon: const Icon(CupertinoIcons.add),
              label: const Text('Legg i dagboka')),
          // Menyen følger dietten som er valgt, og tar bare retter derfra.
          if (dishesFor(store.diet)
                  .where((x) => x.slot == Slot.dinner && x.name == d.name)
                  .firstOrNull
              case final x?) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
                style:
                    OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: () {
                  swapDish(today(), x);
                  toast(context, '${d.name} er middag i dag');
                },
                icon: const Icon(CupertinoIcons.calendar),
                label: const Text('Bruk i ukemenyen i dag')),
          ],
          const SizedBox(height: 20),
          own != null
              ? PicCredit([own], similar: true)
              : PicCredit(dishParts(d)),
        ],
      ),
    );
  }
}
