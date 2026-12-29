import 'dart:math';

import 'data.dart';
import 'diet.dart';
import 'food.dart';
import 'food_pic.dart' show dishParts, dishPicOf;
import 'needs.dart';

part 'menu_diets.dart';
part 'menu_more.dart';

/// Måltidene i løpet av dagen, og hvor stor del av maten de får.
enum Slot {
  breakfast('Frokost', '08:00', .25),
  lunch('Lunsj', '12:00', .25),
  snack('Mellommåltid', '15:00', .1),
  dinner('Middag', '17:00', .3),
  evening('Kveldsmat', '20:00', .1);

  final String label, time;
  final double share;
  const Slot(this.label, this.time, this.share);
}

/// En matvare i et måltid. [food] er navnet i Matvaretabellen, og [grams]
/// mengden i en vanlig porsjon.
class Part {
  final String food, label;
  final double grams;

  /// Proteinkilden i måltidet. Den justeres for seg.
  final bool main;

  /// Mengden er alltid den samme.
  final bool fixed;

  /// Vekten av ett stykke, og navnet på flere, for det man teller.
  final double? piece;
  final String? many;
  const Part(this.food, this.label, this.grams,
      {this.main = false, this.fixed = false, this.piece, this.many});
}

class Dish {
  final Slot slot;
  final String name, how;
  final List<Part> parts;
  const Dish(this.slot, this.name, this.parts, this.how);
}

/// Mengden av en matvare i en porsjon som er regnet ut.
class Serving {
  final Part part;
  final Food food;
  final double grams;
  const Serving(this.part, this.food, this.grams);

  String get text {
    final p = part.piece;
    if (p == null) return '${grams.round()} g ${part.label}';
    final n = (grams / p).round();
    return '$n ${n == 1 ? part.label : part.many ?? part.label}';
  }
}

class Meal {
  final Dish dish;
  final List<Serving> servings;
  const Meal(this.dish, this.servings);
  double sum(num? Function(Food) of) =>
      servings.fold(0, (a, s) => a + (of(s.food) ?? 0) * s.grams / 100);
  double get kcal => sum((f) => f.kcal);
  double get protein => sum((f) => f.protein);
  double get carbs => sum((f) => f.carbs);
  double get fat => sum((f) => f.fat);
  double get fiber => sum((f) => f.fiber);
  double get salt => sum((f) => f.salt);
  double get sat => sum((f) => f.sat);
  double get sugar => sum((f) => f.sugar);
  double get omega3 => sum((f) => f.omega3);
}

double _round(Part p, double grams) {
  final step = p.piece ?? (grams < 50 ? 5.0 : 10.0);
  final n = (grams / step).round();
  return (n < 1 ? 1 : n) * step;
}

/// Lager en porsjon med omtrent [kcal] og [protein]. Proteinkilden regnes
/// først, og resten fyller opp kaloriene. Grønnsaker og andre magre ting står
/// fast.
Meal portion(Dish d, double kcal, double protein, Map<String, Food> foods,
    {double greens = 1, double side = 1, double maxRest = 6}) {
  bool fixed(Part p) => !p.main && (p.fixed || foods[p.food]!.kcal! < 60);
  double size(Part p) => p.fixed
      ? p.grams * side
      : fixed(p)
          ? p.grams * greens
          : p.grams;
  double per(Part p, num? Function(Food) of) =>
      (of(foods[p.food]!) ?? 0) * size(p) / 100;
  double sum(Iterable<Part> ps, num? Function(Food) of) =>
      ps.fold(0, (a, p) => a + per(p, of));
  final main = d.parts.where((p) => p.main);
  final rest = d.parts.where((p) => !p.main && !fixed(p));
  final still = d.parts.where(fixed);
  final k = kcal - sum(still, (f) => f.kcal);
  final q = protein - sum(still, (f) => f.protein);
  final km = sum(main, (f) => f.kcal), pm = sum(main, (f) => f.protein);
  final kr = sum(rest, (f) => f.kcal), pr = sum(rest, (f) => f.protein);
  var a = 1.0;
  if (km > 0) {
    // To likninger: kaloriene og proteinet skal stemme samtidig.
    final det = pm * kr - km * pr;
    a = kr == 0
        ? k / km
        : det.abs() < 1e-6
            ? k / (km + kr)
            : (q * kr - k * pr) / det;
    // En middag skal ha en skikkelig porsjon av det den er oppkalt etter.
    a = a.clamp(d.slot == Slot.dinner && k > 400 ? .75 : .5, 2.2);
    if (a * km > k * .8 && kr > 0) a = k * .8 / km;
    // Blir det for mye tilbehør, tar man mer av hovedsaken.
    a = max(a, min((k - maxRest * kr) / km, 3.5));
  }
  final grams = <Part, double>{
    for (final p in main) p: _round(p, p.grams * a),
    for (final p in still) p: _round(p, size(p)),
  };
  final used = grams.entries.fold(0.0, (s, e) =>
      s + (e.key.main ? foods[e.key.food]!.kcal! * e.value / 100 : 0));
  final b = kr == 0 ? 0.0 : ((k - used) / kr).clamp(.25, maxRest);
  for (final p in rest) {
    grams[p] = _round(p, p.grams * b);
  }
  return Meal(d, [
    for (final p in d.parts) Serving(p, foods[p.food]!, grams[p]!)
  ]);
}

String _key(DateTime day, Slot s) =>
    '${day.toIso8601String().substring(0, 10)} ${s.name}';

/// Retten på menyen. Listene er ulikt lange, så ukene blir forskjellige.
Dish dishFor(DateTime day, Slot slot) {
  final list = [
    for (final d in dishesFor(store.diet))
      if (d.slot == slot) d
  ];
  final own = store.swaps[_key(day, slot)];
  final n = DateTime.utc(day.year, day.month, day.day)
      .difference(DateTime.utc(2024))
      .inDays;
  return list.where((d) => d.name == own).firstOrNull ?? list[n % list.length];
}

/// Bytter en rett på menyen. Bytter som er eldre enn en måned, glemmes.
void swapDish(DateTime day, Dish d) {
  final old = DateTime(day.year, day.month, day.day - 31).toIso8601String();
  store.swaps = {
    for (final e in store.swaps.entries)
      if (e.key.compareTo(old) > 0) e.key: e.value,
    _key(day, d.slot): d.name,
  };
  store.save();
}

/// Retten i en vanlig porsjon, uten å tilpasse den til et mål.
Meal plain(Dish d, Map<String, Food> foods, [double portions = 1]) => Meal(d, [
      for (final p in d.parts)
        Serving(p, foods[p.food]!, _round(p, p.grams * portions))
    ]);

/// Alle rettene i alle diettene, uten gjentakelser.
final allDishes = <Dish>[
  ...{
    for (final p in DietPlan.values.reversed)
      for (final d in dishesFor(p)) d.name: d
  }.values
]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

/// Rettene som matvarer, så man kan søke dem opp og føre en hel porsjon.
List<Food> dishFoods(List<Food> table) {
  final foods = {for (final f in table) f.name: f};
  return [
    for (final d in allDishes)
      if (!foods.containsKey(d.name)) _asFood(plain(d, foods))
  ];
}

Food _asFood(Meal m) {
  final grams = m.servings.fold(0.0, (a, s) => a + s.grams);
  double per(num? Function(Food) of) =>
      (m.sum(of) / grams * 1000).round() / 10;
  return Food(m.dish.name, dishGroup,
      kcal: per((f) => f.kcal),
      protein: per((f) => f.protein),
      carbs: per((f) => f.carbs),
      fat: per((f) => f.fat),
      fiber: per((f) => f.fiber),
      salt: per((f) => f.salt),
      sat: per((f) => f.sat),
      sugar: per((f) => f.sugar),
      omega3: per((f) => f.omega3),
      portions: [('porsjon', grams)],
      keywords: m.servings.map((s) => s.part.label).join(' '),
      pic: dishPicOf(m.dish) ?? dishParts(m.dish).firstOrNull);
}

/// Kalorier og protein menyen lages for når kalkulatoren ikke er brukt.
int get standardKcal => store.diet == DietPlan.deficit ? 1700 : 2000;
const standardProtein = 120;

/// Alle måltidene på en dag. Middagen regnes til slutt og tar opp det de andre
/// måltidene bommet med.
List<Meal> menuFor(DateTime day, Map<String, Food> foods, Needs? needs) {
  final kcal = (needs?.kcal ?? standardKcal).toDouble();
  final protein = (needs?.protein ?? standardProtein).toDouble();
  final limit = needs == null
      ? store.diet == DietPlan.lowCarb
          ? store.carbLimit
          : null
      : needs.maxCarbs;
  List<Meal> make(
          {Set<Slot> sides = const {},
          double greens = 1,
          double side = 1,
          double? maxRest}) =>
      _make(day, foods, kcal, protein, sides, greens, side,
          maxRest ?? (limit == null ? 6 : 5));
  if (limit == null) return make();

  // Lavkarbo: først mindre grønnsaker hvis det trengs, ellers brød, poteter,
  // ris og frukt til så mange måltider som grensen gir plass til.
  bool ok(List<Meal> m) => m.fold(0.0, (a, m) => a + m.carbs) < limit;
  bool enough(List<Meal> m) =>
      m.fold(0.0, (a, m) => a + m.protein) > protein * .85;
  var best = make();
  for (final g in const [.75, .5, .35, .2]) {
    if (ok(best)) break;
    best = make(greens: g);
  }
  for (final r in const [4.0, 3.0, 2.0]) {
    if (ok(best)) break;
    best = make(greens: .2, maxRest: r);
  }
  final sides = <Slot>{};
  for (final s in const [
    Slot.dinner, Slot.breakfast, Slot.lunch, Slot.snack, Slot.evening //
  ]) {
    final more = make(sides: {...sides, s});
    if (ok(more) && enough(more)) {
      sides.add(s);
      best = more;
    }
  }
  if (sides.length == Slot.values.length) {
    for (final x in const [1.25, 1.5, 1.75, 2.0]) {
      final more = make(sides: sides, side: x);
      if (!ok(more) || !enough(more)) break;
      best = more;
    }
  }
  return best;
}

List<Meal> _make(DateTime day, Map<String, Food> foods, double kcal,
    double protein, Set<Slot> sides, double greens, double side,
    double maxRest) {
  Dish dish(Slot s) {
    final d = dishFor(day, s);
    return sides.contains(s) ? _withSide(d, day.day.isEven) : d;
  }

  final out = <Slot, Meal>{};
  for (final s in Slot.values) {
    if (s == Slot.dinner) continue;
    out[s] = portion(dish(s), kcal * s.share, protein * s.share, foods,
        greens: greens, side: side, maxRest: maxRest);
  }
  out[Slot.dinner] = portion(
      dish(Slot.dinner),
      kcal - out.values.fold(0.0, (a, m) => a + m.kcal),
      protein - out.values.fold(0.0, (a, m) => a + m.protein),
      foods,
      greens: greens,
      side: side,
      maxRest: maxRest);
  return [for (final s in Slot.values) out[s]!];
}

// ---- Matvarer som brukes flere steder ----

const _brod = Part('Brød, ekstra grovt (75-100 %), kjøpt', 'skive grovt brød', 80,
    piece: 40, many: 'skiver grovt brød');
const _knekke = Part('Knekkebrød, rug, grovt', 'grovt knekkebrød', 26,
    piece: 13, many: 'grove knekkebrød');
const _egg = Part('Egg, kokt', 'kokt egg', 112,
    main: true, piece: 56, many: 'kokte egg');
const _olje = Part('Rapsolje', 'rapsolje', 5);
const _potet = Part('Potet, høstpotet, kokt', 'kokte poteter', 200);
const _ris = Part('Ris, upolert, naturris, langkornet, kokt', 'kokt fullkornsris', 170);
const _pasta = Part('Pasta, fullkorn, kokt med salt', 'kokt fullkornspasta', 170);
const _brokkoli = Part('Brokkoli, kokt', 'kokt brokkoli', 120);
const _gulrot = Part('Gulrot, kokt', 'kokt gulrot', 100);
const _paprika = Part('Paprika, rød, rå', 'paprika', 60);
const _tomat = Part('Tomat, norsk, rå', 'tomat', 80);
const _agurk = Part('Agurk, norsk, rå', 'agurk', 60);
const _lok = Part('Løk, gul, norsk, rå', 'løk', 50);
const _hakket = Part('Tomat, hakket, tetrapak', 'hakkede tomater', 200);
const _wok = Part('Wokblanding, klassisk', 'wokgrønnsaker', 200);
const _blabar = Part('Blåbær, fryst', 'blåbær', 80);
const _bringebar = Part('Bringebær, rå', 'bringebær', 80);
const _banan = Part('Banan, rå', 'banan', 120, piece: 120, many: 'bananer');
const _eple = Part('Eple, uspesifisert, rå', 'eple', 150, piece: 150);
const _nott = Part('Valnøtter', 'valnøtter', 15);
const _mandler = Part('Mandler', 'mandler', 15);
const _havre = Part('Havregryn', 'havregryn', 60);
const _cottage = Part('Cottage cheese', 'cottage cheese', 150, main: true);
const _skyr = Part('Skyr, med smak, kunstig søtet', 'skyr', 200, main: true);
const _yoghurt = Part('Yoghurt, naturell, 2 % fett, gresk/tyrkisk',
    'gresk yoghurt, 2 % fett', 200, main: true);
const _melk = Part('Lettmelk, 0,5 % fett, vitamin D, uspesifisert', 'lettmelk', 200);
const _avokado = Part('Avokado, rå', 'avokado', 50);
const _kylling =
    Part('Kylling, filet, stekt uten fett', 'stekt kyllingfilet', 140, main: true);
const _kalkun =
    Part('Kalkunfilet, naturell/røkt', 'kalkunpålegg', 60, main: true);
const _laks = Part('Laks, filet, ovnsstekt', 'ovnsbakt laks', 140, main: true);
const _torsk = Part('Torsk, filet, ovnsstekt', 'ovnsbakt torsk', 170, main: true);
const _reker = Part('Reker, kokt', 'reker', 130, main: true);
const _deig = Part('Karbonadedeig, stekt uten fett', 'stekt karbonadedeig', 120, main: true);
const _tunfisk = Part('Tunfisk, i vann, avrent, hermetisk', 'tunfisk i vann', 80, main: true);
const _romme = Part('Yoghurt, naturell, 10 % fett, gresk/tyrkisk',
    'gresk yoghurt, 10 % fett', 40);

const _peanott = Part('Peanøttsmør', 'peanøttsmør', 10);
const _kokosLett =
    Part('Kokosmelk, mager, hermetisk', 'mager kokosmelk', 80);
const _hummus = Part('Hummus', 'hummus', 50);
const _leverpostei = Part('Leverpostei, uspesifisert', 'leverpostei', 40);
const _smor = Part('Smør', 'smør', 10);

/// Rettene i den vanlige menyen.
const dishes = <Dish>[
  // ---- Frokost ----
  Dish(Slot.breakfast, 'Havregrøt med skyr og blåbær',
      [_havre, _melk, _skyr, _blabar, _nott],
      'Kok havregryn i melk og litt vann. Ha skyr, blåbær og nøtter på toppen.'),
  Dish(Slot.breakfast, 'Grovt brød med egg og avokado',
      [_brod, _egg, _avokado, _tomat],
      'Kok eggene i 7–8 minutter. Mos avokadoen på brødet og legg på egg og tomat.'),
  Dish(Slot.breakfast, 'Yoghurt med havregryn og bringebær',
      [_yoghurt, _havre, _bringebar, _mandler],
      'Bland alt i en skål. La den gjerne stå i ti minutter så havregrynene blir myke.'),
  Dish(Slot.breakfast, 'Eggerøre med brød og paprika', [
    Part('Eggerøre, stekt uten fett', 'eggerøre', 150, main: true),
    _brod,
    _paprika,
    _olje
  ], 'Visp egg med litt melk. Stek på svak varme i litt olje mens du rører.'),
  Dish(Slot.breakfast, 'Knekkebrød med cottage cheese og kalkun', [
    Part('Knekkebrød, rug, grovt', 'grovt knekkebrød', 52,
        piece: 13, many: 'grove knekkebrød'),
    _cottage,
    _kalkun,
    _agurk,
    _eple
  ], 'Smør cottage cheese på knekkebrødene, og legg på kalkun og agurk.'),
  Dish(Slot.breakfast, 'Overnattsgrøt med banan', [
    _havre,
    _melk,
    _yoghurt,
    _banan,
    _peanott
  ], 'Rør sammen havregryn, melk og yoghurt om kvelden. Ha på banan og peanøttsmør om morgenen.'),
  Dish(Slot.breakfast, 'Grovt brød med makrell i tomat', [
    _brod,
    Part('Makrell i tomat, 60 % makrell, hermetisk', 'makrell i tomat', 80,
        main: true),
    _agurk,
    _skyr
  ], 'Legg makrell og agurk på brødet. Spis skyr ved siden av.'),
  Dish(Slot.breakfast, 'Omelett med spinat og ost', [
    Part('Egg, rå', 'egg', 168, main: true, piece: 56),
    Part('Spinat, rå', 'spinat', 40),
    Part('Norvegia, gulost, lett', 'lett gulost', 20, main: true),
    _brod
  ], 'Visp eggene og hell dem i panna. Ha på spinat og ost når bunnen har satt seg.'),
  Dish(Slot.breakfast, 'Skyr med banan og müsli av havre',
      [_skyr, _banan, _havre, _mandler],
      'Rist havregryn og mandler i en tørr panne. Strø over skyr og banan.'),
  Dish(Slot.breakfast, 'Grovt rundstykke med røkelaks og egg', [
    Part('Rundstykke, grovt, kjøpt', 'grovt rundstykke', 70,
        piece: 70, many: 'grove rundstykker'),
    Part('Laks, røkt', 'røkelaks', 40, main: true),
    _egg,
    _agurk
  ], 'Del rundstykket og legg på laks, egg i skiver og agurk.'),

  // ---- Lunsj ----
  Dish(Slot.lunch, 'Kyllingsalat med fullkornspasta', [
    _kylling,
    _pasta,
    Part('Salat, gresk, med fetaost, oliven', 'salat med fetaost og oliven', 120),
    _tomat
  ], 'Bland kald pasta og kylling med salaten.'),
  Dish(Slot.lunch, 'Brødskiver med tunfisk og egg',
      [_brod, _tunfisk, _egg, _paprika],
      'Mos tunfisk og egg sammen med litt pepper og legg det på brødet.'),
  Dish(Slot.lunch, 'Wrap med kylling og grønnsaker', [
    Part('Tortilla, wraps/burrito, hvetemel', 'tortillalefse', 62,
        piece: 62, many: 'tortillalefser'),
    _kylling,
    _paprika,
    _agurk,
    _avokado
  ], 'Fyll lefsen med kylling, grønnsaker og avokado, og rull den sammen.'),
  Dish(Slot.lunch, 'Linsesuppe med grovt brød', [
    Part('Linser, røde, hermetisk', 'røde linser', 200, main: true),
    _hakket,
    _lok,
    _gulrot,
    _brod,
    _cottage
  ], 'Fres løk og gulrot, ha i tomater og linser og kok i 15 minutter. Spis med brød og cottage cheese.'),
  Dish(Slot.lunch, 'Rekesmørbrød med egg', [_brod, _reker, _egg, _agurk, _romme],
      'Legg egg, reker og agurk på brødet, med litt gresk yoghurt på toppen.'),
  Dish(Slot.lunch, 'Bakt potet med cottage cheese og skinke', [
    Part('Potet, bakt', 'bakt potet', 250),
    _cottage,
    Part('Kokt skinke', 'kokt skinke', 60, main: true),
    Part('Mais, hermetisk', 'mais', 50),
    _tomat
  ], 'Bak poteten i ovnen på 200 grader i omtrent en time, eller i mikroen i 8–10 minutter.'),
  Dish(Slot.lunch, 'Quinoasalat med laks',
      [Part('Quinoa, kokt', 'kokt quinoa', 150), _laks, _tomat, _agurk],
      'Bruk gjerne laks fra middagen dagen før. Bland alt og press over sitron.'),
  Dish(Slot.lunch, 'Grove knekkebrød med leverpostei og egg', [
    Part('Knekkebrød, rug, grovt', 'grovt knekkebrød', 39,
        piece: 13, many: 'grove knekkebrød'),
    _leverpostei,
    _egg,
    _agurk,
    _skyr
  ], 'Legg leverpostei, egg og agurk på knekkebrødene. Spis skyr til.'),
  Dish(Slot.lunch, 'Kikertsalat med fetaost og kylling', [
    Part('Kikerter, hermetisk', 'kikerter', 150),
    Part('Feta, ost med geitmelk', 'fetaost', 25),
    _kylling,
    _paprika,
    _tomat,
    _olje
  ], 'Skyll kikertene og bland dem med resten.'),
  Dish(Slot.lunch, 'Grovt brød med kalkun og ost', [
    _brod,
    _kalkun,
    Part('Norvegia, gulost, lett', 'lett gulost', 30, main: true),
    _paprika,
    _eple
  ], 'Smør på og ta det med i matboksen, med eplet ved siden av.'),
  Dish(Slot.lunch, 'Nudelsuppe med kylling og egg', [
    Part('Nudler, fullkorn, kokt', 'kokte fullkornsnudler', 180),
    _kylling,
    Part('Egg, kokt', 'kokt egg', 56,
        main: true, piece: 56, many: 'kokte egg'),
    _wok
  ], 'Kok grønnsaker og nudler i buljong. Legg kylling og egg på toppen.'),

  // ---- Mellommåltid ----
  Dish(Slot.snack, 'Skyr med blåbær', [_skyr, _blabar, _mandler],
      'Ha bær og mandler over skyren.'),
  Dish(Slot.snack, 'Eple med cottage cheese og nøtter', [_eple, _cottage, _nott],
      'Del eplet i biter og bland alt.'),
  Dish(Slot.snack, 'Knekkebrød med egg', [_knekke, _egg, _tomat],
      'Legg egg og tomat i skiver på knekkebrødene.'),
  Dish(Slot.snack, 'Yoghurt med bringebær', [_yoghurt, _bringebar, _havre],
      'Rør bærene inn i yoghurten og strø over havregryn.'),
  Dish(Slot.snack, 'Banan og skyr', [_banan, _skyr],
      'Passer godt før eller etter trening.'),
  Dish(Slot.snack, 'Gulrot med hummus og kalkun', [
    Part('Gulrot, norsk, rå', 'gulrot', 100),
    _hummus,
    _kalkun
  ], 'Skjær gulroten i staver og dypp dem i hummus.'),
  Dish(Slot.snack, 'Riskaker med cottage cheese og paprika', [
    Part('Riskaker, usaltet', 'riskake', 16, piece: 8, many: 'riskaker'),
    _cottage,
    _paprika
  ], 'Ha cottage cheese og paprika på riskakene.'),
  Dish(Slot.snack, 'Appelsin, mandler og skyr', [
    Part('Appelsin, rå', 'appelsin', 150, piece: 150, many: 'appelsiner'),
    _skyr,
    _mandler
  ], 'Enkelt å ta med på jobb eller tur.'),

  // ---- Middag ----
  Dish(Slot.dinner, 'Ovnsbakt laks med poteter og brokkoli',
      [_laks, _potet, _brokkoli, _romme],
      'Stek laksen på 180 grader i omtrent 15 minutter. Server med gresk yoghurt og sitron.'),
  Dish(Slot.dinner, 'Kylling med ris og wokgrønnsaker', [
    _kylling, _ris, _wok, _olje,
    Part('Soyasaus', 'soyasaus', 10)
  ], 'Stek kyllingen i strimler til den er gjennomstekt. Ha i grønnsakene de siste minuttene.'),
  Dish(Slot.dinner, 'Linsegryte med ris', [
    Part('Linser, grønne, kokt', 'kokte linser', 200, main: true),
    _hakket, _lok, _gulrot, _ris, _yoghurt
  ], 'Fres løk og gulrot med karri. Ha i linser og tomat og la det koke i 15 minutter. Yoghurt på toppen.'),
  Dish(Slot.dinner, 'Torsk med poteter og gulrot',
      [_torsk, _potet, _gulrot, _smor],
      'Bak torsken på 180 grader i 12–15 minutter. Kok poteter og gulrot.'),
  Dish(Slot.dinner, 'Taco med karbonadedeig', [
    _deig,
    Part('Tortilla, wraps/burrito, hvetemel', 'tortillalefse', 124,
        piece: 62, many: 'tortillalefser'),
    Part('Tomatsalsa', 'tomatsalsa', 60),
    _paprika, _agurk, _romme
  ], 'Stek deigen med spisskummen, paprikapulver og hvitløk. Fyll lefsene med mye grønt.'),
  Dish(Slot.dinner, 'Kyllinggryte med kikerter', [
    _kylling, Part('Kikerter, hermetisk', 'kikerter', 120),
    _hakket, _paprika, _lok, _olje
  ], 'Brun kyllingen, ha i resten og la det småkoke i 20 minutter til kyllingen er gjennomkokt.'),
  Dish(Slot.dinner, 'Reker med fullkornspasta og tomat',
      [_reker, _pasta, _hakket, Part('Spinat, rå', 'spinat', 50), _olje],
      'Varm tomat med hvitløk og spinat. Ha i rekene til slutt, så de ikke blir seige.'),
  Dish(Slot.dinner, 'Kalkun med søtpotet og brokkoli', [
    Part('Kalkun, brystfilet, uten skinn, ovnsstekt', 'stekt kalkunfilet', 130, main: true),
    Part('Søtpotet, ovnsstekt', 'ovnsbakt søtpotet', 220),
    _brokkoli, _olje
  ], 'Bak søtpotet i båter på 200 grader i 30 minutter. Stek kalkunen til den er gjennomstekt.'),
  Dish(Slot.dinner, 'Ørret med ris og agurksalat', [
    Part('Ørret, oppdrett, kokt', 'kokt ørret', 150, main: true),
    _ris, Part('Agurksalat', 'agurksalat', 100), _romme
  ], 'La ørreten trekke i lettsaltet vann i 8–10 minutter. Den skal ikke fosskoke.'),
  Dish(Slot.dinner, 'Omelett med poteter og ost', [
    Part('Egg, rå', 'egg', 168, main: true, piece: 56),
    Part('Norvegia, gulost, lett', 'lett gulost', 30, main: true),
    _potet, _paprika, Part('Spinat, rå', 'spinat', 40), _olje
  ], 'Stek potet i skiver og paprika. Hell over eggene, ha på ost og stek under lokk.'),
  Dish(Slot.dinner, 'Seibiff med løk og poteter', [
    Part('Sei, filet, melpanert, stekt i fett', 'stekt sei', 170, main: true),
    Part('Løk, kokt', 'myk løk', 80), _potet, _gulrot
  ], 'Vend seien i mel og stek den 3 minutter på hver side. Fres løken til den er myk.'),
  Dish(Slot.dinner, 'Spagetti med kjøttsaus', [
    _deig, _pasta, _hakket, _lok, _gulrot
  ], 'Brun deigen med løk og gulrot. Ha i tomat og la sausen koke i minst 20 minutter.'),
  Dish(Slot.dinner, 'Kylling i ovn med rotgrønnsaker', [
    Part('Kylling, lår (overlår og lårklubbe), uten skinn, ovnsstekt',
        'stekt kyllinglår uten skinn og bein', 160, main: true),
    _potet, _gulrot, _lok, _olje
  ], 'Legg alt i en langpanne og stek på 200 grader i 45 minutter, til kyllingen er gjennomstekt.'),
  Dish(Slot.dinner, 'Laksewok med nudler', [
    _laks, Part('Nudler, fullkorn, kokt', 'kokte fullkornsnudler', 170),
    _wok, Part('Soyasaus', 'soyasaus', 10)
  ], 'Stek grønnsakene raskt på høy varme. Vend inn nudler og laks til slutt.'),
  Dish(Slot.dinner, 'Chili med bønner og karbonadedeig', [
    _deig, Part('Bønner, i chilisaus, hermetisk', 'bønner i chilisaus', 200, main: true),
    _hakket, _paprika, _ris
  ], 'Brun deigen, ha i resten og la det koke i 20 minutter. Server med ris.'),
  Dish(Slot.dinner, 'Hyse med potetmos og brokkoli', [
    Part('Hyse, kolje, kokt', 'kokt hyse', 180, main: true),
    Part('Potetmos, potetstappe, hjemmelaget', 'hjemmelaget potetmos', 200),
    _brokkoli
  ], 'La hysa trekke i lettsaltet vann i 6–8 minutter mens du moser potetene.'),
  Dish(Slot.dinner, 'Kyllingwrap med mais og salsa', [
    _kylling,
    Part('Tortilla, wraps/burrito, hvetemel', 'tortillalefse', 124,
        piece: 62, many: 'tortillalefser'),
    Part('Mais, hermetisk', 'mais', 50),
    Part('Tomatsalsa', 'tomatsalsa', 60), _agurk, _romme
  ], 'Stek kyllingen med paprikapulver til den er gjennomstekt, og fyll lefsene.'),
  Dish(Slot.dinner, 'Svinefilet med poteter og grønnsaker', [
    Part('Svin, indrefilet, stekt uten fett', 'stekt svinefilet', 130, main: true),
    _potet, _brokkoli, _gulrot, _olje
  ], 'Brun fileten og stek den ferdig på 180 grader i 15 minutter. La den hvile før du skjærer.'),
  Dish(Slot.dinner, 'Tunfiskpasta', [
    _tunfisk, _pasta, _hakket, _lok, _olje
  ], 'Fres løken og ha i tomat og tunfisk. Bland med pastaen.'),
  Dish(Slot.dinner, 'Kikertgryte med spinat og ris', [
    Part('Kikerter, kokt', 'kokte kikerter', 180, main: true),
    _kokosLett,
    Part('Spinat, rå', 'spinat', 60), _hakket, _ris, _yoghurt
  ], 'Kok kikerter, tomat og kokosmelk med karri i 15 minutter. Ha i spinat til slutt.'),
  Dish(Slot.dinner, 'Biff med bakt potet og salat', [
    Part('Storfe, ytrefilet, stekt uten fett', 'stekt biff', 130, main: true),
    Part('Potet, bakt', 'bakt potet', 220), _tomat, _agurk, _romme
  ], 'Stek biffen 2–3 minutter på hver side og la den hvile i 5 minutter.'),
  Dish(Slot.dinner, 'Fiskekaker med poteter og gulrot', [
    Part('Fiskekaker, kjøpt', 'fiskekaker', 200, main: true), _potet, _gulrot, _agurk
  ], 'Velg fiskekaker med mye fisk. Stek dem i litt olje og server med poteter og gulrot.'),
  Dish(Slot.dinner, 'Kylling med quinoa og ovnsbakt paprika', [
    _kylling, Part('Quinoa, kokt', 'kokt quinoa', 170),
    Part('Paprika, rød, ovnsbakt', 'ovnsbakt paprika', 100), _romme, _olje
  ], 'Bak paprikaen på 200 grader i 20 minutter. Server med gresk yoghurt.'),
  Dish(Slot.dinner, 'Tacosuppe med linser og kylling', [
    Part('Linser, røde, hermetisk', 'røde linser', 120), _kylling, _hakket,
    Part('Mais, hermetisk', 'mais', 60), _paprika, _romme
  ], 'Kok alt unntatt yoghurten i 15 minutter. Ha yoghurten på toppen.'),

  // ---- Kveldsmat ----
  Dish(Slot.evening, 'Cottage cheese med bær', [_cottage, _bringebar, _mandler],
      'Ha bær og mandler over.'),
  Dish(Slot.evening, 'Knekkebrød med kalkun og agurk',
      [_knekke, _kalkun, _agurk, _melk],
      'Legg på kalkun og agurk, og drikk et glass melk til.'),
  Dish(Slot.evening, 'Skive med egg og tomat', [
    Part('Brød, ekstra grovt (75-100 %), kjøpt', 'skive grovt brød', 40,
        piece: 40, many: 'skiver grovt brød'),
    _egg, _tomat
  ], 'Legg egg og tomat på brødet.'),
  Dish(Slot.evening, 'Yoghurt med havregryn og eple', [_yoghurt, _havre, _eple],
      'Riv eplet og bland det i yoghurten med litt kanel.'),
  Dish(Slot.evening, 'Knekkebrød med makrell i tomat', [
    _knekke,
    Part('Makrell i tomat, 60 % makrell, hermetisk', 'makrell i tomat', 60, main: true),
    _agurk
  ], 'Legg makrell og agurk på knekkebrødene.'),
  Dish(Slot.evening, 'Liten havregrøt med skyr', [
    Part('Havregryn', 'havregryn', 30), _skyr, _blabar
  ], 'Kok grøten med vann og ha skyr og bær på toppen.'),
  Dish(Slot.evening, 'Skyr med valnøtter og banan', [_skyr, _nott, _banan],
      'Skjær bananen i skiver og ha den over skyren.'),
  Dish(Slot.evening, 'Skive med ost og paprika', [
    Part('Brød, ekstra grovt (75-100 %), kjøpt', 'skive grovt brød', 40,
        piece: 40, many: 'skiver grovt brød'),
    Part('Norvegia, gulost, lett', 'lett gulost', 25, main: true),
    _paprika, _melk
  ], 'Legg ost og paprika på brødet, og drikk et glass melk til.'),
  ..._moreDishes,
];
