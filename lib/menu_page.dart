import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'diet.dart';
import 'food.dart';
import 'food_pic.dart';
import 'menu.dart';
import 'needs.dart';
import 'needs_page.dart';
import 'report.dart';
import 'ui.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

DateTime _plus(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// Måltidet det er tid for nå. Null når dagens siste er over.
Slot? slotAt(DateTime now) => switch (now.hour) {
      < 10 => Slot.breakfast,
      < 14 => Slot.lunch,
      < 16 => Slot.snack,
      < 19 => Slot.dinner,
      < 23 => Slot.evening,
      _ => null,
    };

/// Neste måltid i matdagboka, og veien til ukemenyen.
class MenuCard extends StatelessWidget {
  const MenuCard({super.key});
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final slot = slotAt(DateTime.now());
    final day = slot == null ? _plus(today(), 1) : today();
    final dish = dishFor(day, slot ?? Slot.breakfast);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const IconTile(CupertinoIcons.calendar, Area.food),
        title: const Text('Ukemeny',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        subtitle: Text(
            '${slot == null ? 'Frokost i morgen' : slot.label}: ${dish.name}',
            style: mutedText),
        trailing: Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
        onTap: () => _open(context, const MenuPage()),
      ),
    );
  }
}

/// Forslag til mat for hele dagen, uke for uke.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key});
  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final _table = loadFoods();
  DateTime day = today();

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final monday = _plus(day, 1 - day.weekday);
    final weeks = (DateTime.utc(monday.year, monday.month, monday.day)
                .difference(DateTime.utc(today().year, today().month,
                    today().day + 1 - today().weekday))
                .inDays /
            7)
        .round();
    return Scaffold(
      appBar: AppBar(title: const Text('Ukemeny')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Row(children: [
            IconButton(
                tooltip: 'Forrige uke',
                icon: const Icon(Icons.chevron_left),
                onPressed: weeks <= 0
                    ? null
                    : () => setState(() =>
                        day = weeks == 1 ? today() : _plus(monday, -7))),
            Expanded(
              child: Text(
                  switch (weeks) {
                    0 => 'Denne uka',
                    1 => 'Neste uke',
                    _ => 'Uke ${weekNumber(monday)}'
                  },
                  textAlign: TextAlign.center,
                  style: titleText),
            ),
            IconButton(
                tooltip: 'Neste uke',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() => day = _plus(monday, 7))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _dayButton(_plus(monday, i))),
          ]),
          const Heading('Diett'),
          DietFields(store.diet, store.carbLimit, store.setDiet),
          if (store.needs?.aim == Aim.down) ...[
            const SizedBox(height: 10),
            EnergyWheel(store.needs!, store.setNeeds),
          ],
          Heading(day == today() ? 'I dag' : cap(dayFmt(day))),
          FutureBuilder(
            future: _table,
            builder: (context, snap) {
              if (snap.hasError) {
                return Text('Fikk ikke hentet matvarene.', style: mutedText);
              }
              if (!snap.hasData) {
                return const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()));
              }
              return _day({for (final f in snap.data!.foods) f.name: f});
            },
          ),
        ],
      ),
    );
  }

  Widget _dayButton(DateTime d) {
    final on = d == day;
    return Semantics(
      selected: on,
      button: true,
      label: dayFmt(d),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => day = d),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              color: on ? accent : surface2,
              borderRadius: BorderRadius.circular(14)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(children: [
              Text(const ['ma', 'ti', 'on', 'to', 'fr', 'lø', 'sø'][d.weekday - 1],
                  style: TextStyle(fontSize: 15, color: on ? onAccent : muted)),
              Text('${d.day}',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: on ? onAccent : null)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _day(Map<String, Food> foods) {
    final n = store.needs;
    final meals = menuFor(day, foods, n);
    double sum(double Function(Meal) of) => meals.fold(0, (a, m) => a + of(m));
    final now = day == today() ? slotAt(DateTime.now()) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          'Hele dagen: ${thousands((sum((m) => m.kcal) / 10).round() * 10.0)} kcal og '
          '${sum((m) => m.protein).round()} g protein.'
          '${store.diet == DietPlan.lowCarb ? '\nKarbohydrat: ${num1((sum((m) => m.carbs) * 10).ceil() / 10)} g.' : ''}',
          style: const TextStyle(fontSize: 17)),
      const SizedBox(height: 4),
      if (n != null)
        Text('Tilpasset målet ditt: ${n.aim.label.toLowerCase()}.',
            style: mutedText)
      else ...[
        Text(
            'Menyen er laget for ${thousands(standardKcal.toDouble())} kcal. ${store.diet == DietPlan.deficit ? 'Velg hvor stort underskuddet skal være i kalkulatoren.' : 'Bruk kalkulatoren for å tilpasse den til deg.'}',
            style: mutedText),
        const SizedBox(height: 10),
        OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: () => openNeeds(context),
            child: const Text('Åpne kalkulatoren')),
      ],
      const SizedBox(height: 16),
      for (final m in meals)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(context, MealPage(day, m.dish.slot, foods)),
              child: Column(children: [
                DishPic(m.dish),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${m.dish.slot.label} · ${m.dish.slot.time}${m.dish.slot == now ? ' · nå' : ''}',
                                style: m.dish.slot == now
                                    ? TextStyle(
                                        color: accent,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600)
                                    : mutedText),
                            const SizedBox(height: 6),
                            Text(m.dish.name,
                                style: const TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 6),
                            Text(
                                '${thousands(m.kcal.roundToDouble())} kcal, ${m.protein.round()} g protein${store.diet == DietPlan.lowCarb ? '\n${num1((m.carbs * 10).round() / 10)} g karbohydrat' : ''}',
                                style: const TextStyle(
                                    fontSize: 16, fontFeatures: tabular)),
                          ]),
                    ),
                    const SizedBox(width: 10),
                    Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      Text(
          'Dette er forslag. Tåler du ikke noe i en rett, bytter du den til en annen. '
          'Tallene er regnet ut fra Matvaretabellen.',
          style: mutedText),
    ]);
  }
}

/// Ett måltid: hva det består av, og hvordan det lages.
class MealPage extends StatelessWidget {
  final DateTime day;
  final Slot slot;
  final Map<String, Food> foods;
  const MealPage(this.day, this.slot, this.foods, {super.key});

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final m = menuFor(day, foods, store.needs)
        .firstWhere((m) => m.dish.slot == slot);
    Widget row(Serving s) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            FoodPic(s.food),
            const SizedBox(width: 14),
            Expanded(
                child: Text(s.text, style: const TextStyle(fontSize: 18))),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(slot.label)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: DishPic(m.dish, height: 230)),
          const SizedBox(height: 14),
          Text(m.dish.name,
              style:
                  const TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('${thousands(m.kcal.roundToDouble())} kcal',
              style: TextStyle(
                  color: accent, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              '${m.protein.round()} g protein, ${m.carbs.round()} g karbohydrat og ${m.fat.round()} g fett',
              style: const TextStyle(fontSize: 17)),
          const Heading('Dette trenger du'),
          Group(
              indent: 88,
              children: [for (final s in m.servings) row(s)]),
          const SizedBox(height: 8),
          Text('Kjøtt, fisk, ris, pasta og poteter er veid ferdig tilberedt.',
              style: mutedText),
          const Heading('Slik gjør du'),
          Text(m.dish.how, style: const TextStyle(fontSize: 18, height: 1.45)),
          const SizedBox(height: 24),
          // Dagboka er for det man har spist, ikke for dager som kommer.
          if (!day.isAfter(today()))
            FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: () {
                  for (final s in m.servings) {
                    store.addEaten(Eaten(day, s.food, s.grams));
                  }
                  toast(context, '${m.dish.name} er lagt i dagboka');
                  Navigator.pop(context);
                },
                icon: const Icon(CupertinoIcons.add),
                label: const Text('Legg i dagboka')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: () => _open(context, SwapPage(day, dishFor(day, slot))),
              icon: const Icon(CupertinoIcons.arrow_2_squarepath),
              label: const Text('Bytt rett')),
          const SizedBox(height: 20),
          switch (dishPicOf(m.dish)) {
            final own? => PicCredit([own], similar: true),
            null => PicCredit(dishParts(m.dish)),
          },
        ],
      ),
    );
  }
}

/// Alle retter til samme måltid. En liste, for navnene er for lange til et hjul.
class SwapPage extends StatefulWidget {
  final DateTime day;
  final Dish now;
  const SwapPage(this.day, this.now, {super.key});
  @override
  State<SwapPage> createState() => _SwapPageState();
}

class _SwapPageState extends State<SwapPage> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final words = query.toLowerCase().split(RegExp(r'[\s,]+'));
    final hits = [
      for (final d in dishesFor(store.diet))
        if (d.slot == widget.now.slot && words.every(_text(d).contains)) d
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Bytt rett')),
      body: ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: hits.length + 1,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: i == 0 ? _search(hits.length) : _card(hits[i - 1]),
        ),
      ),
    );
  }

  String _text(Dish d) =>
      '${d.name} ${d.parts.map((p) => p.label).join(' ')}'.toLowerCase();

  Widget _search(int count) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          onChanged: (v) => setState(() => query = v.trim()),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            hintText: 'Søk, for eksempel kylling',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: surface,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 12),
        Text(
            count == 0
                ? 'Ingen retter passer til søket.'
                : count == 1
                    ? '1 rett'
                    : '$count retter',
            style: mutedText),
      ]);

  Widget _card(Dish d) {
    final on = d.name == widget.now.name;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        DishPic(d, height: 140),
        ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          title: Text(d.name,
              style:
                  const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
          trailing: on ? Icon(CupertinoIcons.checkmark, color: accent) : null,
          selected: on,
          onTap: () {
            swapDish(widget.day, d);
            Navigator.pop(context);
          },
        ),
      ]),
    );
  }
}
