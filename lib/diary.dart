import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'food.dart';
import 'menu_page.dart';
import 'needs_page.dart';
import 'scan.dart';
import 'ui.dart';

/// Helsedirektoratets råd for voksne.
const maxSalt = 6;

/// Delene i sirkelen. Rekkefølgen er valgt så naboer kan skilles fra
/// hverandre også av fargeblinde.
enum Nutrient {
  protein('Protein', Color(0xFF338CED)),
  carbs('Karbohydrat', Color(0xFFE76624)),
  fat('Fett', Color(0xFF00A888)),
  fiber('Kostfiber', Color(0xFFD28E05)),
  salt('Salt', Color(0xFFE24D8B));

  final String label;
  final Color color;
  const Nutrient(this.label, this.color);

  num? of(Food f) => switch (this) {
        protein => f.protein,
        carbs => f.carbs,
        fat => f.fat,
        fiber => f.fiber,
        salt => f.salt,
      };
}

/// Summen for en dag, og hvor mange matvarer som mangler verdien.
(double, int) sumOf(Iterable<Eaten> eaten, num? Function(Food) value) {
  var sum = 0.0, missing = 0;
  for (final e in eaten) {
    final v = value(e.food);
    v == null ? missing++ : sum += v * e.grams / 100;
  }
  return (sum, missing);
}

class DiaryPage extends StatefulWidget {
  const DiaryPage({super.key});
  @override
  State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  // null følger dagens dato, også når appen står åpen over midnatt.
  DateTime? chosen;

  void _move(DateTime day, int days) => setState(() {
        final d = DateTime(day.year, day.month, day.day + days);
        chosen = d.isBefore(today()) ? d : null;
      });

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final now = today(), day = chosen ?? now;
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final eaten = store.eaten.where((e) => e.day == day).toList();
    final sums = {for (final n in Nutrient.values) n: sumOf(eaten, n.of)};
    final (kcal, noKcal) = sumOf(eaten, (f) => f.kcal);
    final total = sums.values.fold(0.0, (a, s) => a + s.$1);
    final (salt, noSalt) = sums[Nutrient.salt]!;
    return Scaffold(
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 8 + bottomInset(context)),
        child: Row(children: [
          Expanded(
            child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: () => scanFood(context, day: day),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Skann')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => AddFoodPage(day))),
                icon: const Icon(Icons.add),
                label: const FittedBox(
                    fit: BoxFit.scaleDown, child: Text('Legg til mat'))),
          ),
        ]),
      ),
      body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(children: [
          IconButton(
              tooltip: 'Forrige dag',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _move(day, -1)),
          Expanded(
            child: Text(
                day == now
                    ? 'I dag'
                    : day == yesterday
                        ? 'I går'
                        : cap(dayFmt(day)),
                textAlign: TextAlign.center,
                style: titleText),
          ),
          IconButton(
              tooltip: 'Neste dag',
              icon: const Icon(Icons.chevron_right),
              onPressed: day == now ? null : () => _move(day, 1)),
        ]),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              SizedBox.square(
                dimension: 138,
                child: CustomPaint(
                  painter: _Ring([
                    for (final n in Nutrient.values) (n.color, sums[n]!.$1)
                  ]),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(thousands(kcal),
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.5)),
                      Text('kcal', style: mutedText),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(children: [
                  for (final n in Nutrient.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Container(
                            width: 6,
                            height: 38,
                            decoration: BoxDecoration(
                                color: n.color,
                                borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(n.label,
                                        style: TextStyle(
                                            color: muted, fontSize: 15))),
                                // Prosenten står inntil grammene, ikke ute til
                                // høyre.
                                Wrap(
                                    spacing: 10,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(formatNum(sums[n]!.$1, 'g'),
                                          style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: tabular)),
                                      Text(_percent(sums[n]!.$1, total),
                                          style: mutedText),
                                    ]),
                              ]),
                        ),
                      ]),
                    ),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        const MenuCard(),
        const SizedBox(height: 12),
        NeedsCard(kcal, {for (final n in Nutrient.values) n: sums[n]!.$1}),
        const Heading('Dette har du spist'),
        if (eaten.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Ingenting er lagt inn denne dagen.',
                  style: mutedText),
            ),
          )
        else
          Group(children: [
            for (final e in eaten)
              ListTile(
                title: Text(e.food.name),
                subtitle: Text(formatNum(e.grams, 'g'), style: mutedText),
                trailing: Text(
                    formatKcal(e.food.kcal == null
                        ? null
                        : e.food.kcal! * e.grams / 100),
                    style:
                        const TextStyle(fontSize: 16, fontFeatures: tabular)),
                onTap: () => showFood(context, e.food, entry: e),
              ),
          ]),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Salt: ${formatNum(salt, 'g')} av høyst $maxSalt g',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                      value: min(salt / maxSalt, 1),
                      color: Nutrient.salt.color,
                      backgroundColor: surface2,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4)),
                  const SizedBox(height: 10),
                  Text(
                      salt > maxSalt
                          ? 'Du er over Helsedirektoratets råd for en dag.'
                          : 'Helsedirektoratets råd for voksne per dag.',
                      style: mutedText),
                ]),
          ),
        ),
        if (noKcal > 0 || sums.values.any((s) => s.$2 > 0))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
                'Noen matvarer mangler tall, så summen kan være for lav: ${[
                  if (noKcal > 0) 'kalorier ($noKcal)',
                  for (final n in Nutrient.values)
                    if (sums[n]!.$2 > 0)
                      '${n.label.toLowerCase()} (${n == Nutrient.salt ? noSalt : sums[n]!.$2})',
                ].join(', ')}.',
                style: mutedText),
          ),
      ],
      ),
    );
  }
}

String _percent(double v, double total) {
  if (v <= 0 || total <= 0) return '0 %';
  final p = v / total * 100;
  return p < 1 ? '< 1 %' : '${p.round()} %';
}

class _Ring extends CustomPainter {
  final List<(Color, double)> parts;
  _Ring(this.parts);

  @override
  void paint(Canvas canvas, Size size) {
    const width = 16.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final shown = parts.where((p) => p.$2 > 0).toList();
    final total = shown.fold(0.0, (a, p) => a + p.$2);
    if (total <= 0) {
      canvas.drawArc(rect, 0, 2 * pi, false, paint..color = surface2);
      return;
    }
    // To punkter luft mellom delene.
    final gap = shown.length < 2 ? 0.0 : 2 / (rect.width / 2);
    var start = -pi / 2;
    for (final (color, value) in shown) {
      final sweep = value / total * 2 * pi;
      // Små deler, som salt, skal fortsatt synes.
      canvas.drawArc(rect, start + gap / 2, max(sweep - gap, 0.02), false,
          paint..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring old) => true;
}

/// Søk etter det du har spist, og legg det til på [day].
class AddFoodPage extends StatefulWidget {
  final DateTime day;
  const AddFoodPage(this.day, {super.key});
  @override
  State<AddFoodPage> createState() => _AddFoodPageState();
}

class _AddFoodPageState extends State<AddFoodPage> {
  final table = loadFoods();
  String q = '';

  Future<void> _then(Future<bool> added) async {
    final nav = Navigator.of(context);
    if (await added && mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final query = q.trim();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          onChanged: (v) => setState(() => q = v),
          decoration: const InputDecoration(
              hintText: 'Hva har du spist?', border: InputBorder.none),
        ),
        actions: [
          IconButton(
              tooltip: 'Skann',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _then(scanFood(context, day: widget.day))),
        ],
      ),
      body: FutureBuilder(
        future: table,
        builder: (context, snap) {
          final recent = <String, Food>{
            for (final e in store.eaten.reversed) e.food.name: e.food
          }.values;
          final all = [...store.foods, ...?snap.data?.foods];
          final hits = query.isEmpty
              // Slår opp matvaren på nytt, så porsjonene er med.
              ? [
                  for (final r in recent.take(20))
                    all.where((f) => f.name == r.name).firstOrNull ?? r
                ]
              : bestFirst(all.where((f) => f.matches(query)), query);
          return ListView.builder(
            key: ValueKey(query),
            padding: const EdgeInsets.only(bottom: 32),
            itemCount: hits.length + 1,
            itemBuilder: (context, i) {
              if (i == hits.length) {
                return ListTile(
                  leading: Icon(Icons.add, color: accent),
                  title: Text(query.isEmpty
                      ? 'Lag en egen matvare'
                      : 'Lag «$query» som egen matvare'),
                  onTap: () => _then(editFood(
                      context,
                      Food(query, myFoods,
                          code: 'egen-${DateTime.now().microsecondsSinceEpoch}'),
                      'Fyll inn tallene fra pakken eller oppskriften.',
                      day: widget.day)),
                );
              }
              final f = hits[i];
              return ListTile(
                shape: rowLine,
                title: Text(f.name),
                subtitle: Text(f.group, style: mutedText),
                trailing: Text(formatKcal(f.kcal),
                    style:
                        const TextStyle(fontSize: 16, fontFeatures: tabular)),
                onTap: () => _then(showFood(context, f, day: widget.day)),
              );
            },
          );
        },
      ),
    );
  }
}

/// Navn som begynner med det første ordet i søket, kommer først.
List<Food> bestFirst(Iterable<Food> foods, String query) {
  final q = query.toLowerCase().split(RegExp(r'[\s,]+')).first;
  bool starts(Food f) => f.name.toLowerCase().startsWith(q);
  return [...foods.where(starts), ...foods.where((f) => !starts(f))];
}
