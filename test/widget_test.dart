import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPicker, CupertinoSwitch;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treningsapp/body.dart';
import 'package:treningsapp/ryp.dart';
import 'package:treningsapp/interval.dart';
import 'package:treningsapp/menu.dart';
import 'package:treningsapp/menu_page.dart';
import 'package:treningsapp/diet.dart';
import 'package:treningsapp/needs.dart';
import 'package:treningsapp/next.dart';
import 'package:treningsapp/plates.dart';
import 'package:treningsapp/report.dart';
import 'package:treningsapp/round.dart';
import 'package:treningsapp/backup.dart';
import 'package:treningsapp/data.dart';
import 'package:treningsapp/diary.dart';
import 'package:treningsapp/dinners.dart';
import 'package:treningsapp/fasting.dart';
import 'package:treningsapp/food.dart';
import 'package:treningsapp/food_pic.dart';
import 'package:treningsapp/food_pics.dart';
import 'package:treningsapp/garmin.dart';
import 'package:treningsapp/health.dart';
import 'package:treningsapp/health_page.dart';
import 'package:treningsapp/ui.dart';
import 'package:treningsapp/main.dart';
import 'package:treningsapp/media.dart';
import 'package:treningsapp/scan.dart';
import 'package:treningsapp/trip.dart';
import 'package:treningsapp/trip_map.dart';
import 'package:treningsapp/update.dart';

Future<void> scrollTo(WidgetTester t, Finder f) async {
  await t.dragUntilVisible(f, find.byType(ListView).last, const Offset(0, -150));
  await t.pumpAndSettle();
}

/// Åpner hjulet i raden [label], ruller til valg nummer [index] og lagrer.
Future<void> spin(WidgetTester t, String label, int index) async {
  await t.tap(find.text(label));
  await t.pumpAndSettle();
  final wheel = t.widget<CupertinoPicker>(find.byType(CupertinoPicker));
  wheel.scrollController!.jumpToItem(index);
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('Ferdig'));
  await t.pumpAndSettle();
}

/// Åpner en fane, og en del av den når [part] er satt.
Future<void> go(WidgetTester t, String tab, [String? part]) async {
  await t.tap(find.text(tab).last);
  await t.pumpAndSettle();
  if (part == null) return;
  await t.tap(find.text(part).first);
  await t.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });

  void log(double kg, int reps) {
    store.startWorkout('Test', [ProgramItem('benk', 3, 5, 60)]);
    for (final s in store.active!.exs.first.sets) {
      s
        ..kg = kg
        ..reps = reps
        ..done = true;
    }
  }

  test('rekord, forslag og forrige vekt', () {
    log(60, 5);
    expect(store.finishWorkout(), isEmpty, reason: 'første gang er ingen rekord');
    log(62.5, 5);
    expect(store.finishWorkout(), ['Benkpress']);
    final e = store.buildEx(ProgramItem('benk', 4, 5, 60));
    expect(e.sets.map((s) => s.kg), everyElement(62.5));
    expect(store.suggestion(e), 65);
    log(65, 4);
    store.finishWorkout();
    expect(store.suggestion(e), isNull);
  });

  test('data overlever omstart, og ugyldig kopi endrer ingenting', () async {
    log(60, 5);
    store.finishWorkout();
    log(70, 3);
    store.saveActive();
    await store.load();
    expect(store.history.single.volume, 900);
    expect(store.active!.exs.first.sets.first.kg, 70);
    final copy = store.export();
    expect(store.import('{"programs":[]}'), isFalse);
    expect(store.export(), copy);
    expect(store.import(copy), isTrue);
    expect(store.export(), copy);
  });

  test('versjoner sammenlignes som tall', () {
    expect(isNewer('1.10.0', '1.9.2'), isTrue);
    expect(isNewer('1.4.0', '1.4.0'), isFalse);
    expect(isNewer('1.3.9', '1.4.0'), isFalse);
    expect(isNewer('2.0', '1.4.1'), isTrue);
  });

  test('leser utgivelse fra GitHub', () {
    final r = Release.parse({
      'tag_name': 'v1.5.0',
      'assets': [
        {'name': 'notat.txt', 'browser_download_url': 'x', 'size': 1},
        {'name': 'A.apk', 'browser_download_url': 'https://y', 'size': 9},
      ]
    })!;
    expect((r.version, r.url, r.size), ('1.5.0', 'https://y', 9));
    expect(Release.parse({'tag_name': 'v1', 'assets': []}), isNull);
  });

  test('tallformat', () {
    expect(kgFmt(100), '100');
    expect(kgFmt(62.5), '62,5');
    expect(kgFmt(1.25), '1,25');
    expect(thousands(12345), '12\u00A0345');
  });

  test('starttest gir 15 % mindre, avrundet', () {
    expect(workingWeight(100), 85);
    expect(workingWeight(60), 50); // 51
    expect(workingWeight(10), 9); // 8,5
    expect(workingWeight(0.5), 1);
  });

  test('8-ukersprogram fra start til slutt', () async {
    log(120, 5); // tung økt fra før skal ikke styre vekten
    store.finishWorkout();
    store.createPlan(store.programs.take(2).toList(), 3);
    store.setTest('benk', 100);
    store.startPlanWorkout();
    final benk = store.active!.exs.firstWhere((e) => e.exId == 'benk');
    expect(benk.sets.map((s) => (s.kg, s.reps)), everyElement((85.0, 12)));
    expect(benk.sets.length, 3);
    for (final s in benk.sets) {
      s.done = true;
    }
    store.finishWorkout();
    expect(store.suggestion(benk), 87.5);
    expect(store.plan!.next.name, 'Helkropp dag 2');

    // En vanlig økt teller ikke med.
    log(60, 5);
    store.finishWorkout();
    expect(store.plan!.done, 1);

    await store.load();
    expect(store.plan!.weights['benk'], 85);
    while (!store.plan!.finished) {
      expect(store.plan!.week, store.plan!.done ~/ 3 + 1);
      store.startPlanWorkout();
      store.active!.exs.first.sets.first.done = true;
      store.finishWorkout();
    }
    expect(store.plan!.done, 24);
  });

  test('vekten øker målbart hver uke mot 10-repsvekten', () {
    expect(raised(85, 0), (85, 0));
    expect(raised(85, 1), (87.5, 0));
    expect(raised(85, 4), (92.5, 1)); // for lite til 2,5 kg: én rep mer
    expect(raised(85, 7), (100, 0));
    for (final base in [3.0, 9.0, 19.0, 20.0, 42.5, 62.0, 200.0]) {
      for (var l = 1; l < 8; l++) {
        final (a, ra) = raised(base, l - 1);
        final (b, rb) = raised(base, l);
        expect(b > a || b == a && rb == ra + 1, isTrue, reason: '$base $l');
      }
    }
  });

  test('planen øker når settene klares, og holder vekten ellers', () async {
    store.createPlan([
      Program('a', 'A', [ProgramItem('benk', 3, 12, 60)])
    ], 2);
    store.setTest('benk', 100);
    List<(double?, int?)> run({int reps = 0, double? kg}) {
      store.startPlanWorkout();
      final e = store.active!.exs.single;
      final planned = [for (final s in e.sets) (s.kg, s.reps)];
      for (final s in e.sets) {
        s
          ..done = true
          ..kg = kg ?? s.kg
          ..reps = s.reps! + reps;
      }
      store.finishWorkout();
      return planned;
    }

    expect(run().first, (85, 12)); // uke 1
    expect(run().first, (85, 12)); // samme uke, samme vekt
    await store.load();
    expect(run().first, (87.5, 12)); // uke 2
    expect(run(reps: -2).first, (87.5, 12)); // klarte ikke alt
    expect(run().first, (87.5, 12)); // uke 3, vekten holdes
    expect(run(kg: 95).first, (87.5, 12)); // brukeren går tyngre
    expect(run().first, (97.5, 12)); // uke 4 bygger på det

    // Et vanlig program får samme vekt, men beholder egne reps.
    store.startWorkout('Vanlig', [ProgramItem('benk', 5, 5, 60)]);
    expect(store.active!.exs.single.sets.map((s) => (s.kg, s.reps)),
        everyElement((97.5, 5)));
    store.discardWorkout();
  });

  test('plan fra før 1.11 fortsetter på vekten den hadde', () {
    store.createPlan(store.programs.take(1).toList(), 3);
    store.setTest('benk', 100);
    final old = jsonDecode(store.export()) as Map;
    (old['plan'] as Map)
      ..remove('levels')
      ..remove('cleared')
      ..['done'] = 9;
    expect(store.import(jsonEncode(old)), isTrue);
    expect(store.plan!.week, 4);
    expect(store.plan!.target('benk'), (85, 0));
  });

  test('sikkerhetskopi fra versjon 1.0 kan hentes inn', () {
    expect(
        store.import('{"programs":[],"custom":[],"goal":3,"history":[{"name":"A",'
            '"start":"2026-12-25T17:00:00","end":"2026-12-25T18:00:00","exs":[]}]}'),
        isTrue);
    expect(store.programs.map((p) => p.id), ['hk_1', 'hk_2', 'hk_3']);
    // Slettede dager skal ikke dukke opp igjen.
    store.programs.removeAt(0);
    expect(store.import(store.export()), isTrue);
    expect(store.programs.length, 2);
    expect(store.plan, isNull);
    expect(store.history.single.plan, isFalse);
  });

  testWidgets('sett opp 8 uker og ta starttesten', (t) async {
    t.view.physicalSize = const Size(360, 1600);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(const App());
    await go(t, 'Trening');
    await t.tap(find.text('Sett opp'));
    await t.pumpAndSettle();
    await spin(t, 'Program', 4);
    await scrollTo(t, find.text('Videre til starttesten'));
    await t.tap(find.text('Videre til starttesten'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '80');
    await t.pump();
    expect(find.text('Start på 3 × 12 med 67,5 kg'), findsOneWidget);
    expect(find.text('Mål i uke 8: 80 kg × 12'), findsOneWidget);
    await scrollTo(t, find.text('Ferdig'));
    await t.tap(find.text('Ferdig'));
    await t.pumpAndSettle();
    expect(find.text('Uke 1 av 8'), findsOneWidget);
    await t.tap(find.text('Start neste økt'));
    await t.pumpAndSettle();
    expect(find.text('67,5'), findsNWidgets(3));
    await t.pumpWidget(const SizedBox());
  });

  test('alle øvelser i ferdige programmer finnes', () {
    for (final p in defaultPrograms()) {
      for (final i in p.items) {
        expect(store.ex(i.exId).name, isNot('Slettet øvelse'), reason: i.exId);
      }
    }
  });

  testWidgets('rediger en dag i 8-ukersprogrammet', (t) async {
    t.view.physicalSize = const Size(400, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    store.createPlan(store.programs.take(3).toList(), 3);
    await t.pumpWidget(const App());
    await go(t, 'Trening');
    await t.tap(find.byTooltip('Valg for 8-ukersprogrammet'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rediger øvelsene'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ferdig'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Fjern øvelse').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Lagre'));
    await t.pumpAndSettle();
    expect(store.plan!.days.first.items.first.exId, 'benk');
    expect(store.programs.first.items.first.exId, 'kneboy');
  });

  test('øvelsene har unike id-er og navn, og kjente muskelgrupper', () {
    expect({for (final e in builtIn) e.id}.length, builtIn.length);
    expect({for (final e in builtIn) e.name}.length, builtIn.length);
    expect({for (final e in builtIn) e.muscle}, muscles.toSet());
    expect(media.keys.toSet(), {for (final e in builtIn) e.id});
  });

  testWidgets('filter på muskelgruppe', (t) async {
    await t.pumpWidget(const App());
    await go(t, 'Trening');
    await scrollTo(t, find.text('Nytt'));
    await t.tap(find.text('Nytt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Legg til øvelse'));
    await t.pumpAndSettle();
    expect(find.text('Knebøy'), findsOneWidget);
    await spin(t, 'Muskelgruppe', 1 + muscles.indexOf('Rygg'));
    expect(find.text('Knebøy'), findsNothing);
    expect(find.text('Markløft'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'shrugs');
    await t.pumpAndSettle();
    expect(find.textContaining('Shrugs'), findsNWidgets(4));
  });

  test('alle innebygde øvelser har bilder som finnes', () {
    for (final e in builtIn) {
      final m = media[e.id];
      expect(m, isNotNull, reason: e.id);
      for (var n = 1; n <= m!.frames; n++) {
        expect(File('assets/ex/${e.id}_$n.webp').existsSync(), isTrue,
            reason: e.id);
      }
      expect(File('assets/clip/${e.id}.webp').existsSync(), m.wger != null,
          reason: e.id);
    }
  });

  testWidgets('trykk på bildet viser øvelsen', (t) async {
    store.startWorkout('Test', [ProgramItem('kneboy', 3, 5, 60)]);
    await t.pumpWidget(const App());
    await t.tap(find.text('Økt i gang. Trykk for å fortsette.'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Vis hvordan Knebøy gjøres'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('Everkinetic'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('hel økt på liten skjerm med stor tekst', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(const App());
    await go(t, 'Trening');
    await scrollTo(t, find.text('Start'));
    await t.tap(find.text('Start').first);
    await t.pumpAndSettle();
    expect(find.text('Knebøy'), findsOneWidget);

    // Kan ikke krysse av uten vekt.
    await t.tap(find.byTooltip('Fullfør sett 1').first);
    await t.pump();
    expect(store.active!.doneSets, isEmpty);

    await t.enterText(find.byType(TextField).first, '82,5');
    await t.tap(find.byTooltip('Fullfør sett 1').first);
    await t.pump();
    expect(find.text('Hvile 2:00'), findsOneWidget);
    expect(store.active!.exs.first.sets.map((s) => s.kg), everyElement(82.5));
    expect(find.text('82,5'), findsNWidgets(3));

    // Linjen må tegnes på nytt når hvilen endres.
    await t.tap(find.text('−15 s'));
    await t.pump();
    expect(find.text('Hvile 1:45'), findsOneWidget);

    await t.tap(find.text('Hopp over'));
    await t.pump();
    await t.tap(find.text('Fullfør'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Fullfør').last);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Bra jobba!'), findsOneWidget);
    await t.tap(find.text('Ferdig'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).last, const Offset(0, 2000));
    await t.pumpAndSettle();
    await go(t, 'Hjem');
    expect(find.text('1 av 3 økter denne uka'), findsOneWidget);
    for (final part in ['Framgang', 'Historikk', 'Programmer']) {
      await go(t, 'Trening', part);
    }
    await scrollTo(t, find.text('Helkropp dag 1'));
    await t.tap(find.text('Helkropp dag 1'));
    await t.pumpAndSettle();
    expect(find.text('Rediger program'), findsOneWidget);
  });

  test('alle matvarer er med, og hver kombinasjon av filtre gir treff', () {
    final t = FoodTable.parse(File('assets/mat.json').readAsStringSync());
    expect(t.foods.length, greaterThan(2000));
    expect(t.foods.map((f) => f.group).toSet(), t.groups.toSet());
    Iterable<String> hits(Set<Diet> on) => t.foods
        .where((f) => on.every((d) => d.test(f)))
        .map((f) => f.name);
    for (final carbs in [<Diet>{}, {Diet.lavKarbo}, {Diet.myeKarbo}]) {
      for (final kcal in [<Diet>{}, {Diet.lavKalori}]) {
        for (final protein in [<Diet>{}, {Diet.myeProtein}]) {
          expect(hits({...carbs, ...kcal, ...protein}), isNotEmpty);
        }
      }
    }
    expect(hits({Diet.lavKarbo, Diet.myeProtein}),
        contains('Kylling, filet, uten skinn, rå'));
    expect(hits({Diet.lavKalori, Diet.myeKarbo}), contains('Banan, rå'));
    expect(hits({Diet.lavKalori, Diet.myeKarbo}),
        isNot(contains('Kylling, filet, uten skinn, rå')));
  });

  test('ukjente verdier treffer ingen filtre, og lav og mye karbo utelukker hverandre', () {
    expect(Diet.values.where((d) => d.test(const Food('x', 'y'))), isEmpty);
    expect(toggleDiet({Diet.lavKarbo, Diet.myeProtein}, Diet.myeKarbo),
        {Diet.myeProtein, Diet.myeKarbo});
    expect(toggleDiet({Diet.lavKarbo}, Diet.lavKarbo), isEmpty);
  });

  testWidgets('kosthold: kombinerer filtre, søker og viser porsjon', (t) async {
    final all = (await t.runAsync(loadFoods))!.foods;
    expect(all.length, greaterThan(14000));
    await t.pumpWidget(const App());
    await go(t, 'Mat', 'Matvarer');
    expect(find.text('${all.length} matvarer'), findsOneWidget);
    await t.tap(find.text('Lav kalori'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mye karbo'));
    await t.pumpAndSettle();
    expect(
        find.text(
            '${all.where((f) => f.kcal != null && f.kcal! <= 150 && f.carbs != null && f.carbs! >= 15).length} matvarer'),
        findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'banan rå');
    await t.pumpAndSettle();
    await t.dragUntilVisible(find.text('Banan, rå'),
        find.byType(CustomScrollView), const Offset(0, -100));
    await t.tap(find.text('Banan, rå'));
    await t.pumpAndSettle();
    expect(find.text('88 kcal'), findsWidgets);
    expect(find.text('Kostfiber'), findsOneWidget);
  });

  test('finner varenummer i strekkoder og QR-koder', () {
    const code = '7038010009457';
    expect(gtinFrom(code), code);
    expect(gtinFrom('0$code'), code);
    expect(gtinFrom('https://id.gs1.org/01/0$code/10/ABC?17=270101'), code);
    expect(gtinFrom('https://tine.no/01/0$code'), code);
    expect(gtinFrom('(01)0$code(17)270101'), code);
    expect(gtinFrom('\u001d010${code}17270101'), code);
    expect(gtinFrom('036000291452'), '0036000291452');
    expect(gtinFrom('96385074'), '96385074');
    for (final bad in ['7038010009458', 'https://tine.no', '', '123', '00000000']) {
      expect(gtinFrom(bad), isNull, reason: bad);
    }
  });

  test('leser vare fra Open Food Facts', () {
    final f = parseProduct('1', {
      'product': {
        'product_name': 'Leverpostei',
        'brands': 'Gilde,Nortura',
        'serving_quantity': '15',
        'nutriments': {
          'energy_100g': 1000,
          'proteins_100g': '9.4',
          'carbohydrates_100g': 4.6,
          'fat_100g': 400,
        }
      }
    })!;
    expect((f.name, f.kcal, f.protein, f.carbs, f.fat),
        ('Leverpostei, Gilde', 239, 9.4, 4.6, null));
    expect(f.portions, [('porsjon', 15)]);
    expect(f.complete, isTrue);
    expect(parseProduct('1', {'status': 0}), isNull);
    expect(parseProduct('1', {'product': {}})!.complete, isFalse);
  });

  test('skannede varer overlever omstart og sikkerhetskopi', () async {
    store.saveFood(const Food('Skyr', myFoods,
        code: '1', kcal: 62, protein: 11, carbs: 4, portions: [('beger', 160)]));
    store.saveFood(const Food('Skyr vanilje', myFoods, code: '1', kcal: 70));
    await store.load();
    expect(store.foods.single.name, 'Skyr vanilje');
    final copy = store.export();
    store.removeFood(store.foods.single);
    expect(store.import(copy), isTrue);
    expect(store.foods.single.code, '1');
    // Kopier fra før 1.8 har ingen skannede varer.
    final old = jsonDecode(copy) as Map..remove('foods');
    expect(store.import(jsonEncode(old)), isTrue);
    expect(store.foods, isEmpty);
  });

  testWidgets('skannet vare: oppslag, ukjent vare og uten nett', (t) async {
    final real = lookUp;
    addTearDown(() => lookUp = real);
    await t.runAsync(loadFoods);
    await t.pumpWidget(const App());
    await go(t, 'Mat', 'Matvarer');
    Future<void> scan(String code) async {
      openCode(t.element(find.byType(FoodPage)), code);
      await t.pumpAndSettle();
    }

    lookUp = (code) async => Food('Testskyr', myFoods,
        code: code, kcal: 62, protein: 11, carbs: 4, source: 'Open Food Facts');
    await scan('11');
    expect(find.textContaining('Kilde: Open Food Facts'), findsOneWidget);
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    expect(find.text('${(await loadFoods()).foods.length + 1} matvarer'),
        findsOneWidget);

    // Varer som følger med appen, slås ikke opp på nett.
    final shop = (await loadFoods()).foods.last;
    lookUp = (_) async => throw const SocketException('uten nett');
    await scan(shop.code!);
    expect(find.text(shop.name), findsWidgets);
    expect(find.text('Slett'), findsNothing);
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();

    // Lagrede varer trenger ikke nett.
    lookUp = (_) async => throw const SocketException('uten nett');
    await scan('11');
    expect(find.textContaining('Kilde: Open Food Facts'), findsOneWidget);
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    await scan('22');
    expect(find.text('Fikk ikke slått opp varen'), findsOneWidget);
    lookUp = (_) async => null;
    await t.tap(find.text('Prøv igjen'));
    await t.pumpAndSettle();

    await scrollTo(t, find.text('Lagre'));
    await t.tap(find.text('Lagre'));
    await t.pumpAndSettle();
    expect(find.text('Skriv et navn'), findsOneWidget);
    for (final (i, v) in ['Mors brød', '250', '8,5', '45'].indexed) {
      await t.enterText(find.byType(TextFormField).at(i), v);
    }
    await t.ensureVisible(find.text('Lagre'));
    await t.pumpAndSettle();
    await t.tap(find.text('Lagre'));
    await t.pumpAndSettle();
    expect(find.textContaining('Tallene har du lagt inn selv'), findsOneWidget);
    expect(store.foods.map((f) => (f.code, f.protein)),
        [('22', 8.5), ('11', 11)]);
    await t.ensureVisible(find.text('Slett'));
    await t.pumpAndSettle();
    await t.tap(find.text('Slett'));
    await t.pumpAndSettle();
    await t.tap(find.text('Slett').last);
    await t.pumpAndSettle();
    expect(store.foods.single.code, '11');
  });

  test('dagboka summerer, tåler ukjente tall og overlever omstart', () async {
    const brod = Food('Brød', myFoods,
        code: '1', kcal: 250, protein: 8, carbs: 45, salt: 1.2);
    final day = DateTime(2026, 3, 29);
    store.saveFood(brod);
    store.addEaten(Eaten(day, brod, 80));
    store.addEaten(Eaten(day, const Food('Ukjent', 'x', kcal: 100), 50));
    store.removeFood(brod);
    await store.load();
    expect(store.eaten.map((e) => e.day), everyElement(day));
    expect(sumOf(store.eaten, (f) => f.kcal), (250, 0));
    final (salt, missing) = sumOf(store.eaten, Nutrient.salt.of);
    expect(salt, closeTo(0.96, 1e-9));
    expect(missing, 1);
    store.changeEaten(store.eaten.first);
    expect(store.eaten.single.food.name, 'Ukjent');
    final old = jsonDecode(store.export()) as Map..remove('eaten');
    expect(store.import(jsonEncode(old)), isTrue);
    expect(store.eaten, isEmpty);
  });

  test('søk overser komma og rekkefølge', () {
    const f = Food('Poteter, kokt', 'Poteter');
    expect(f.matches('potet, kokt'), isTrue);
    expect(f.matches('kokt potet'), isTrue);
    expect(f.matches(''), isTrue);
    expect(f.matches('stekt potet'), isFalse);
    const laks = Food('Kokt laks med poteter', 'Fisk');
    expect(bestFirst([laks, f], 'potet, kokt'), [f, laks]);
  });

  test('salt er med i matvarelista og fra Open Food Facts', () {
    final t = FoodTable.parse(File('assets/mat.json').readAsStringSync());
    expect(t.foods.where((f) => f.salt == null).length, lessThan(10));
    Food off(Map n) => parseProduct('1', {'product': {'nutriments': n}})!;
    expect(off({'salt_100g': 1.3}).salt, 1.3);
    expect(off({'sodium_100g': 0.4}).salt, 1);
  });

  testWidgets('dagbok: søk, før en porsjon, endre og fjern', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(loadFoods);
    await t.pumpWidget(const App());
    await go(t, 'Mat', 'Dagbok');
    expect(find.text('I dag'), findsOneWidget);
    expect(find.text('Skann'), findsOneWidget);
    await t.tap(find.text('Legg til mat'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'banan, rå');
    await t.pumpAndSettle();
    await t.tap(find.text('Banan, rå'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '200');
    await t.pumpAndSettle();
    await t.tap(find.text('Legg til i dagboka'));
    await t.pumpAndSettle();
    expect(store.eaten.single.grams, 200);
    expect(store.eaten.single.day, today());
    expect(find.byType(AddFoodPage), findsNothing);
    expect(find.text('176'), findsOneWidget);

    await scrollTo(t, find.text('176 kcal'));
    await t.tap(find.text('176 kcal'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '0');
    await t.pumpAndSettle();
    expect(find.text('Skriv en mengde opptil 10 kg'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '50,5');
    await t.pumpAndSettle();
    await t.tap(find.text('Lagre'));
    await t.pumpAndSettle();
    expect(store.eaten.single.grams, 50.5);
    await t.tap(find.text('Banan, rå'));
    await t.pumpAndSettle();
    await t.tap(find.text('Fjern fra dagboka'));
    await t.pumpAndSettle();
    expect(store.eaten, isEmpty);
  });

  test('påminnelser under faste holder natta fri', () {
    final start = DateTime(2026, 1, 10, 20);
    final f = Fasting(start: start);
    List<(int, int, int)> times(DateTime now) => [
          for (final r in remindersFor(f, now)) (r.id, r.at.day, r.at.hour)
        ];
    expect(times(start),
        [(11, 11, 7), (10, 11, 8), (10, 11, 10), (12, 11, 12)]);
    expect(times(DateTime(2026, 1, 11, 9)), [(10, 11, 10), (12, 11, 12)]);
    f
      ..drinkEvery = 0
      ..saltReminder = false;
    expect(times(start), [(12, 11, 12)]);
    f.start = null;
    expect(times(start), isEmpty);
    // En uke må få plass i lista på Android-siden.
    final week = remindersFor(
        Fasting(start: start, hours: 168, drinkEvery: 1), start);
    expect(week.length, lessThan(150));
    expect(week.where((r) => r.id == 11).length, 7);
    expect(week.last.at, DateTime(2026, 1, 17, 20));
    expect(week.last.text, contains('1 uke'));
  });

  test('faste og drikke overlever omstart, og drikke nullstilles hver dag',
      () async {
    store.changeFasting((f) => f
      ..start = DateTime(2026, 1, 10, 20)
      ..hours = 18
      ..drink(200)
      ..drink(-500)
      ..drink(500));
    await store.load();
    expect(store.fasting.end, DateTime(2026, 1, 11, 14));
    expect(store.fasting.waterToday, 500);
    store.fasting.waterDay = DateTime(2026, 1, 10);
    expect(store.fasting.waterToday, 0);
    final old = jsonDecode(store.export()) as Map..remove('fasting');
    expect(store.import(jsonEncode(old)), isTrue);
    expect(store.fasting.start, isNull);
  });

  testWidgets('faste på liten skjerm: start, drikk og avslutt', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(const App());
    await go(t, 'Mat', 'Faste');
    await spin(t, 'Lengde', fastLengths.indexOf(18));
    await t.tap(find.text('Start fasten'));
    await t.pumpAndSettle();
    expect(find.text('av 18 timer'), findsOneWidget);
    expect(store.fasting.hours, 18);
    await scrollTo(t, find.text('+ Glass, 2 dl'));
    await t.tap(find.text('+ Glass, 2 dl'));
    await t.pumpAndSettle();
    expect(find.text('Drikke i dag: 0,2 liter av 2 liter'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, 800));
    await t.pumpAndSettle();
    await t.tap(find.text('Avslutt fasten'));
    await t.pumpAndSettle();
    await t.tap(find.text('Avslutt'));
    await t.pumpAndSettle();
    expect(store.fasting.start, isNull);

    await spin(t, 'Lengde', fastLengths.indexOf(168));
    await t.ensureVisible(find.text('Start fasten'));
    await t.pumpAndSettle();
    await t.tap(find.text('Start fasten'));
    await t.pumpAndSettle();
    expect(find.textContaining('i samråd med lege'), findsOneWidget);
    await t.tap(find.text('Avbryt'));
    await t.pumpAndSettle();
    expect(store.fasting.start, isNull);
  });

  test('leser målinger fra Garmin i både gram og kilo', () {
    final a = Body.parse({
      'timestampGMT': 1766700000000,
      'weight': 82300.0,
      'bmi': 24.6,
      'bodyFat': 18.2,
      'bodyWater': 59.8,
      'boneMass': 3500,
      'muscleMass': 36100,
      'visceralFat': null,
      'metabolicAge': 1.2e12,
    })!;
    expect((a.weight, a.bone, a.muscle, a.fat), (82.3, 3.5, 36.1, 18.2));
    expect((a.visceral, a.age), (null, null));
    final b = Body.parse(
        {'calendarDate': '2026-12-01', 'weight': 82.3, 'boneMass': 3.5})!;
    expect((b.weight, b.bone, b.time), (82.3, 3.5, DateTime(2026, 12, 1)));
    expect(Body.parse({'calendarDate': '2026-12-01'}), isNull);
    expect(Body.fromJson(jsonDecode(jsonEncode(a))).toJson(), a.toJson());
  });

  test('henter fra Garmin: historikk, nye målinger og feil', () async {
    HttpOverrides.global = null; // testene sperrer ellers nettet
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final now = DateTime.now();
    final data = <DateTime, num>{
      DateTime(now.year, now.month, now.day - 1500, 7): 90000,
      DateTime(now.year, now.month, now.day - 2, 7): 85000,
    };
    var validKey = 'riktig', tokens = 0, expire = false, status = 200;
    final ranges = <int>[];
    server.listen((req) async {
      final auth = req.headers.value('authorization');
      final res = req.response;
      if (req.method == 'POST') {
        if (auth == 'ApiKey $validKey') {
          res.write('token${++tokens}');
        } else {
          res.statusCode = 401;
        }
      } else if (auth != 'Bearer token$tokens' || expire) {
        expire = false;
        res.statusCode = 401;
      } else if (status != 200) {
        res.statusCode = status;
      } else {
        final [a, b] = req.uri.pathSegments.skip(3).map(DateTime.parse).toList();
        ranges.add(b.difference(a).inDays);
        res.write(jsonEncode([
          for (final e in data.entries)
            if (!e.key.isBefore(a) &&
                e.key.isBefore(b.add(const Duration(days: 1))))
              {'timestampGMT': e.key.millisecondsSinceEpoch, 'weight': e.value}
        ]));
      }
      await res.close();
    });
    final g = Garmin('http://127.0.0.1:${server.port}');
    expect(await g.connect('feil'), contains('godtar ikke nøkkelen'));
    expect(g.connected, isFalse);
    expect(await g.connect('riktig'), isNull);
    expect(g.list.map((b) => b.weight), [90, 85]);
    expect(ranges, everyElement(lessThanOrEqualTo(364)));

    // Ny måling, og den forrige er slettet i Garmin. Tilgangen er utløpt.
    data
      ..remove(data.keys.last)
      ..[DateTime(now.year, now.month, now.day - 1, 7)] = 84500;
    expire = true;
    ranges.clear();
    await g.sync();
    expect(g.error, isNull);
    expect(g.list.map((b) => b.weight), [90, 84.5]);
    expect(ranges.length, 1);
    expect(tokens, 2);

    status = 429;
    await g.sync();
    expect(g.error, contains('for mange'));
    expect(g.list.length, 2, reason: 'målingene beholdes ved feil');
    final again = Garmin();
    await again.load();
    expect(again.list.length, 2);
    status = 200;
    validKey = 'ny';
    expire = true;
    await g.sync();
    expect(g.error, contains('godtar ikke nøkkelen'));
    await g.disconnect();
    expect((g.connected, g.list.length), (false, 0));
  });

  testWidgets('vektfanen forklarer hvordan Garmin kobles til', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(const App());
    await go(t, 'Helse', 'Vekt');
    expect(find.text('Koble til Garmin-vekten'), findsOneWidget);
    await scrollTo(t, find.text('Koble til'));
    await t.tap(find.text('Koble til'));
    await t.pumpAndSettle();
    expect(find.text('Lim inn hele nøkkelen, uten mellomrom.'), findsOneWidget);
  });

  testWidgets('temaet byttes i innstillinger og huskes', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(const App());
    Color? back() => Theme.of(t.element(find.byType(ListView).last))
        .scaffoldBackgroundColor;
    expect(back(), AppTheme.glass.palette.bg);
    await t.tap(find.byTooltip('Innstillinger'));
    await t.pumpAndSettle();
    for (final theme in [...AppTheme.values.skip(1), AppTheme.glass]) {
      await spin(t, 'Tema', theme.index);
      expect(find.text(theme.label), findsOneWidget);
      expect(back(), theme.palette.bg);
    }
    await spin(t, 'Tema', AppTheme.original.index);
    // Avbryt endrer ingenting.
    await t.tap(find.text('Tema'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Avbryt'));
    await t.pumpAndSettle();
    await spin(t, 'Økter per uke', 4);
    expect(store.weeklyGoal, 5);
    await store.load();
    expect(AppTheme.current, AppTheme.original);
    final old = jsonDecode(store.export()) as Map..remove('theme');
    expect(store.import(jsonEncode(old)), isTrue);
    expect(AppTheme.current, AppTheme.original);
  });

  testWidgets('alle faner får plass i alle temaer på liten skjerm', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.runAsync(loadFoods);
    for (final theme in AppTheme.values) {
      store.theme = theme.name;
      await t.pumpWidget(App(key: ValueKey(theme)));
      for (final (tab, part) in [
        ('Trening', 'Framgang'),
        ('Trening', 'Historikk'),
        ('Trening', 'Programmer'),
        ('Mat', 'Matvarer'),
        ('Mat', 'Middager'),
        ('Mat', 'Faste'),
        ('Mat', 'Dagbok'),
        ('Helse', 'Vekt'),
        ('Helse', 'Health'),
        ('Hjem', null),
      ]) {
        await go(t, tab, part);
      }
    }
  });

  testWidgets('målingene ligger under år og måned', (t) async {
    t.view.physicalSize = const Size(400, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(garmin.disconnect);
    garmin
      ..lastSync = DateTime.now()
      ..list = [
        Body(DateTime(2025, 11, 3), 90),
        Body(DateTime(2026, 1, 5), 86),
        Body(DateTime(2026, 3, 1), 84),
        Body(DateTime(2026, 3, 9), 82),
      ];
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: BodyPage(preview: true))));
    await t.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    expect(find.text('Mars'), findsOneWidget);
    expect(find.text('2 målinger, snitt 83 kg'), findsOneWidget);
    expect(find.text('Mandag 9. mars'), findsOneWidget);
    expect(find.text('Januar'), findsOneWidget);
    expect(find.textContaining('5. januar'), findsNothing);
    expect(find.text('November'), findsNothing);
    await t.tap(find.text('Januar'));
    await t.pumpAndSettle();
    expect(find.textContaining('5. januar'), findsOneWidget);
    await t.tap(find.text('2025'));
    await t.pumpAndSettle();
    expect(find.text('November'), findsOneWidget);
    await t.tap(find.text('2026'));
    await t.pumpAndSettle();
    expect(find.text('Mars'), findsNothing);
  });

  testWidgets('hjem viser dagen og åpner riktig del', (t) async {
    // Høy nok til søndager også, da ukesrapporten ligger øverst.
    t.view.physicalSize = const Size(720, 2000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    addTearDown(garmin.disconnect);
    final now = DateTime.now();
    garmin.list = [
      Body(now.subtract(const Duration(days: 20)), 84),
      Body(now, 82.5),
    ];
    store
      ..addEaten(Eaten(
          today(), const Food('Egg', 'Egg', kcal: 140, protein: 12.0), 200))
      ..changeFasting((f) => f
        ..drink(500)
        ..start = now.subtract(const Duration(hours: 3, minutes: 5)));
    await t.pumpWidget(const App());
    expect(find.text('280 kcal'), findsOneWidget);
    expect(find.text('24 g protein'), findsOneWidget);
    expect(find.text('0,5 liter'), findsOneWidget);
    expect(find.text('3 t 5 min'), findsOneWidget);
    expect(find.text('82,5 kg'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pumpAndSettle();
    await t.tap(find.text('3 t 5 min'));
    await t.pumpAndSettle();
    expect(find.text('Avslutt fasten'), findsOneWidget);
    await go(t, 'Hjem');
    await t.tap(find.text('Velg en økt'));
    await t.pumpAndSettle();
    expect(find.text('Sett opp'), findsOneWidget);
  });

  testWidgets('se etter oppdatering laster ned og åpner installasjonen',
      (t) async {
    HttpOverrides.global = null;
    const channel = MethodChannel('treningsapp/native');
    final calls = <String>[];
    var allowed = false;
    final dir = Directory.systemTemp.createTempSync('oppdatering');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (c) async {
      calls.add(c.method);
      return switch (c.method) {
        'version' => '1.0.0',
        'canInstall' => allowed,
        'askInstall' => allowed = true,
        'cacheDir' => dir.path,
        _ => null,
      };
    });
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    var version = '1.0.0';
    final server = (await t.runAsync(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0)))!;
    final base = 'http://127.0.0.1:${server.port}';
    server.listen((r) {
      r.response.write(r.uri.path == '/app.apk'
          ? 'x' * 1000
          : jsonEncode({
              'tag_name': 'v$version',
              'assets': [
                {
                  'name': 'a.apk',
                  'browser_download_url': '$base/app.apk',
                  'size': 1000
                }
              ]
            }));
      r.response.close();
    });
    final before = updater.latest;
    updater.latest = base;
    addTearDown(() async {
      updater
        ..latest = before
        ..available = null;
      await server.close(force: true);
    });
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    await t.pumpWidget(const App());
    await t.tap(find.byTooltip('Innstillinger'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Se etter oppdatering'));
    await t.pumpAndSettle();
    await t.tap(find.text('Se etter oppdatering'));
    await settle();
    expect(find.text('Du har nyeste versjon (1.0.0).'), findsOneWidget);
    expect(calls, isNot(contains('installApk')));

    version = '1.1.0';
    await t.tap(find.text('Se etter oppdatering'));
    await settle();
    expect(find.text('Tillat oppdateringer'), findsOneWidget);
    await t.tap(find.text('Åpne innstillinger'));
    await settle();
    expect(calls.last, 'installApk');
    expect(File('${dir.path}/oppdatering.apk').lengthSync(), 1000);
    expect(updater.busy, isFalse);
  });

  test('lettere vekter følger trinnene på stanga', () {
    expect(lighter(60).take(3), [60, 57.5, 55]);
    expect(lighter(61).take(3), [61, 60, 57.5]);
    expect(lighter(21).take(4), [21, 20, 19, 18]);
    expect(lighter(3), [3, 2, 1]);
    expect(lighter(1), [1]);
  });

  test('programmet fortsetter fra vekten som ble satt ned', () async {
    store.createPlan([
      Program('a', 'A', [ProgramItem('benk', 3, 12, 60)])
    ], 1);
    store.setTest('benk', 100);
    store.startPlanWorkout();
    var e = store.active!.exs.single;
    e.sets.first.done = true; // ett sett på 85 først
    store.lower(e, 75);
    expect(e.sets.map((s) => s.kg), [85, 75, 75]);
    // Overlever at appen lukkes midt i økta.
    await store.load();
    e = store.active!.exs.single;
    expect(e.lowered, 75);
    // Å velge vekten programmet satte, angrer.
    store.lower(e, 85);
    expect((e.lowered, e.sets.last.kg), (null, 85));
    store.lower(e, 75);
    for (final s in e.sets) {
      s.done = true;
    }
    store.finishWorkout();
    expect(store.plan!.weights['benk'], 75);
    // Alle settene ble klart, så neste uke øker den fra 75.
    expect(store.plan!.target('benk'), raised(75, 1));

    // Klares ikke alle repsene, holdes den nye vekten.
    store.startPlanWorkout();
    e = store.active!.exs.single;
    store.lower(e, 70);
    e.sets.first
      ..done = true
      ..reps = 8;
    store.finishWorkout();
    expect(store.plan!.target('benk'), (70, 0));

    // Også uten et eneste fullført sett.
    store.startPlanWorkout();
    store.lower(store.active!.exs.single, 60);
    store.finishWorkout();
    expect(store.plan!.target('benk'), (60, 0));

    // Og i en vanlig økt. Forkastes økta, endres ingenting.
    store.startWorkout('Vanlig', [ProgramItem('benk', 3, 5, 60)]);
    store.lower(store.active!.exs.single, 50);
    store.discardWorkout();
    expect(store.plan!.target('benk'), (60, 0));
    store.startWorkout('Vanlig', [ProgramItem('benk', 3, 5, 60)]);
    store.lower(store.active!.exs.single, 50);
    store.finishWorkout();
    expect(store.plan!.target('benk'), (50, 0));
  });

  testWidgets('sett ned vekten midt i økta', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    store.createPlan([
      Program('a', 'A', [ProgramItem('benk', 3, 12, 60)])
    ], 1);
    store.setTest('benk', 100);
    store.startPlanWorkout();
    await t.pumpWidget(const App());
    await t.tap(find.text('Økt i gang. Trykk for å fortsette.'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('For tungt?'));
    await t.pumpAndSettle();
    await t.tap(find.text('For tungt?'));
    await t.pumpAndSettle();
    expect(find.text('85 kg (som nå)'), findsOneWidget);
    await t.tap(find.byTooltip('Ferdig')); // forslaget, ti prosent ned
    await t.pumpAndSettle();
    expect(find.text('77,5'), findsNWidgets(3));
    expect(find.textContaining('Satt ned fra 85 til 77,5 kg'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('ingen knapp for øvelser uten vekt fra programmet', (t) async {
    log(60, 5);
    await t.pumpWidget(const App());
    await t.tap(find.text('Økt i gang. Trykk for å fortsette.'));
    await t.pumpAndSettle();
    expect(find.text('For tungt?'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('nullstill programmet og start på nytt', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    store.createPlan([
      Program('a', 'A', [ProgramItem('benk', 3, 12, 60)])
    ], 2);
    store.setTest('benk', 100);
    for (var i = 0; i < 3; i++) {
      store.startPlanWorkout();
      for (final s in store.active!.exs.single.sets) {
        s.done = true;
      }
      store.finishWorkout();
    }
    store.startPlanWorkout();
    await t.pumpWidget(const App());
    await go(t, 'Trening');
    expect(find.text('Uke 2 av 8'), findsOneWidget);

    Future<void> tapReset() async {
      await t.ensureVisible(find.text('Nullstill programmet'));
      await t.pumpAndSettle();
      await t.tap(find.text('Nullstill programmet'));
      await t.pumpAndSettle();
    }

    await tapReset();
    expect(find.textContaining('i gang, forkastes'), findsOneWidget);
    await t.tap(find.text('Avbryt'));
    await t.pumpAndSettle();
    expect((store.plan!.done, store.active != null), (3, true));

    await tapReset();
    await t.tap(find.text('Nullstill'));
    await t.pumpAndSettle();
    expect(find.text('Starttest'), findsOneWidget);
    await scrollTo(t, find.text('Ikke testet ennå'));
    expect(find.text('Ikke testet ennå'), findsOneWidget);
    await store.load();
    final p = store.plan!;
    expect((p.done, p.week, p.perWeek), (0, 1, 2));
    expect((p.tests.length, p.weights.length, p.target('benk')), (0, 0, null));
    expect(p.days.single.items.single.exId, 'benk');
    expect(store.active, isNull);
    expect(store.history.length, 3);
  });

  test('nullstilling lar en vanlig økt i gang være', () {
    store.createPlan(store.programs.take(1).toList(), 2);
    log(60, 5);
    store.resetPlan();
    expect(store.active, isNotNull);
  });

  testWidgets('nullstill uketelleren uten å miste økter', (t) async {
    void done() {
      log(60, 5);
      store.finishWorkout();
    }

    // Uka før, med ukesmålet nådd, skal ikke røres.
    final now = DateTime.now();
    for (var i = 0; i < 3; i++) {
      final d = weekStart(now).subtract(const Duration(days: 3));
      store.history.add(Workout('Før', d, [], end: d));
    }
    for (var i = 0; i < 34; i++) {
      done();
    }
    await t.pumpWidget(const App());
    expect(find.text('34 av 3 økter denne uka'), findsOneWidget);
    expect(store.streak, 2);
    await t.tap(find.byTooltip('Valg for uka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Nullstill uka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Nullstill'));
    await t.pumpAndSettle();
    expect(find.text('0 av 3 økter denne uka'), findsOneWidget);
    expect(store.history.length, 37);
    expect(store.streak, 1);

    // Nye økter teller, også etter omstart.
    await store.load();
    done();
    await t.pumpAndSettle();
    expect(find.text('1 av 3 økter denne uka'), findsOneWidget);
    await t.tap(find.byTooltip('Valg for uka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Angre nullstilling'));
    await t.pumpAndSettle();
    expect(find.text('35 av 3 økter denne uka'), findsOneWidget);
    expect(find.text('Angre nullstilling'), findsNothing);
  });

  testWidgets('nullstill framgangen uten å miste økter', (t) async {
    log(100, 5);
    store.finishWorkout();
    await t.pumpWidget(const App());
    await go(t, 'Trening', 'Framgang');
    final before = store.best('benk');
    await t.drag(find.byType(ListView), const Offset(0, -1500));
    await t.pumpAndSettle();
    await t.tap(find.text('Nullstill framgangen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Nullstill'));
    await t.pumpAndSettle();
    expect(find.textContaining('Fullfør en økt'), findsOneWidget);
    expect((store.history.length, store.best('benk')), (1, 0));

    // En lettere økt starter en ny kurve, også etter omstart.
    await store.load();
    log(60, 5);
    store.finishWorkout();
    await t.pumpAndSettle();
    expect(store.series('benk').length, 1);
    expect(store.best('benk'), lessThan(before));
    await t.drag(find.byType(ListView), const Offset(0, -1500));
    await t.pumpAndSettle();
    await t.tap(find.text('Angre nullstilling'));
    await t.pumpAndSettle();
    expect((store.series('benk').length, store.best('benk')), (2, before));
    expect(find.text('Angre nullstilling'), findsNothing);
  });

  testWidgets('slett all historikk, og angre', (t) async {
    store.createPlan(store.programs.take(1).toList(), 2);
    for (var i = 0; i < 3; i++) {
      log(60, 5);
      store.finishWorkout();
    }
    await t.pumpWidget(const App());
    await go(t, 'Trening', 'Historikk');
    expect(find.text('3 økter'), findsOneWidget);
    Future<void> clear() async {
      await t.tap(find.text('Slett alt'));
      await t.pumpAndSettle();
      await t.tap(find.text('Slett alt').last);
      await t.pumpAndSettle();
    }

    await t.tap(find.text('Slett alt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Avbryt'));
    await t.pumpAndSettle();
    expect(store.history.length, 3);

    await clear();
    expect(store.history, isEmpty);
    expect(store.plan, isNotNull);
    expect(find.textContaining('Øktene dine havner her'), findsOneWidget);
    await t.tap(find.text('Angre'));
    await t.pumpAndSettle();
    expect(store.history.length, 3);

    await clear();
    await t.pump(const Duration(seconds: 11));
    await t.pumpAndSettle();
    expect(find.text('Angre'), findsNothing);
    await store.load();
    expect((store.history.length, store.best('benk')), (0, 0));
  });

  testWidgets('tekststørrelsen velges i innstillingene og huskes', (t) async {
    await t.pumpWidget(const App());
    double size() =>
        MediaQuery.textScalerOf(t.element(find.text('Trening').last)).scale(10);
    expect(size(), 10);
    await t.tap(find.byTooltip('Innstillinger'));
    await t.pumpAndSettle();
    await spin(t, 'Tekststørrelse', 2);
    expect(size(), 13);
    await store.load();
    expect(store.textSize, 'huge');
    // Allerede stor skrift på telefonen: samlet stopper det på 1,6.
    expect(TextSize.huge.apply(const TextScaler.linear(1.5)).scale(10), 16);
    expect(TextSize.huge.apply(const TextScaler.linear(2)).scale(10), 20);
  });

  testWidgets('settet som står for tur er merket', (t) async {
    t.view.physicalSize = const Size(400, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    store.startWorkout('A', [
      ProgramItem('benk', 2, 5, 0),
      ProgramItem('kneboy', 2, 5, 0),
    ]);
    for (final s in store.active!.exs.expand((e) => e.sets)) {
      s.kg = 50;
    }
    await t.pumpWidget(const App());
    await t.tap(find.text('Økt i gang. Trykk for å fortsette.'));
    await t.pumpAndSettle();
    final marked = find.byWidgetPredicate((w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).color == palette.selected);
    Finder inMarked(String tip) =>
        find.descendant(of: marked, matching: find.byTooltip(tip));
    expect(marked, findsOneWidget);
    expect(inMarked('Fullfør sett 1'), findsOneWidget);
    await t.tap(find.byTooltip('Fullfør sett 1').first);
    await t.pump();
    expect(marked, findsOneWidget);
    expect(inMarked('Fullfør sett 2'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test('skiver på hver side', () {
    final all = {...allPlates}..remove(.5);
    expect(platesFor(65, 20, all)!.$1, [20, 2.5]);
    expect(platesFor(65, 20, all)!.$2, 0);
    expect(platesFor(140, 20, all)!.$1, [25, 25, 10]);
    expect(platesFor(20, 20, all)!.$1, isEmpty);
    expect(platesFor(15, 20, all), isNull);
    expect(platesFor(62.5, 20, {20.0, 10.0})!.$1, [20]);
    expect(platesFor(62.5, 20, {20.0, 10.0})!.$2, 1.25);
    expect(platesText([25, 25, 10, 1.25]), '2 × 25 + 10 + 1,25');
    expect(barFor(store.ex('kneboy')), 20);
    expect(barFor(store.ex('skrabenk')), 0);
    expect(barFor(store.ex('hack_stang')), 20);
    expect(barFor(store.ex('fransk_declez')), 0); // EZ-stang veier noe annet
  });

  testWidgets('notat og skiver i økta', (t) async {
    t.view.physicalSize = const Size(360, 1600);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    log(65, 5);
    await t.pumpWidget(const App());
    await t.tap(find.text('Økt i gang. Trykk for å fortsette.'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Valg for Benkpress'));
    await t.pumpAndSettle();
    await t.tap(find.text('Skriv et notat'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Benk i hull 3');
    await t.tap(find.text('Lagre'));
    await t.pumpAndSettle();
    expect(find.text('Benk i hull 3'), findsOneWidget);
    await t.tap(find.text('20 + 2,5 kg'));
    await t.pumpAndSettle();
    expect(find.text('Skiver der du trener'), findsOneWidget);
    await t.ensureVisible(find.text('2,5 kg'));
    await t.pumpAndSettle();
    await t.tap(find.text('2,5 kg'));
    await t.pumpAndSettle();
    expect(find.text('20 + 2 × 1,25 kg'), findsWidgets);
    await t.tapAt(const Offset(180, 10));
    await t.pumpAndSettle();
    await store.load();
    expect(store.notes, {'benk': 'Benk i hull 3'});
    expect(store.plates, isNot(contains(2.5)));
    store.setNote('benk', ' ');
    expect(store.notes, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('forslaget om lettere vekt kan tas i bruk', (t) async {
    t.view.physicalSize = const Size(360, 1600);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    store.createRyp(Ryp.grunn);
    store.setTest('kneboy', 100);
    store.setTest('rdl', 100);
    store.plan!.done = 7;
    store.startPlanWorkout();
    for (final e in store.active!.exs.take(2)) {
      for (final s in e.sets) {
        s
          ..done = true
          ..reps = 7;
      }
    }
    await t.pumpWidget(const App());
    await t.tap(find.text('Økt i gang. Trykk for å fortsette.'));
    await t.pumpAndSettle();
    await t.tap(find.text('Fullfør'));
    await t.pumpAndSettle();
    await t.tap(find.text('Fullfør').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Ferdig'));
    await t.pumpAndSettle();
    expect(find.text('92,5 kg'), findsNWidgets(2));
    await t.tap(find.byType(CupertinoSwitch).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Bruk lettere vekt'));
    await t.pumpAndSettle();
    expect(store.plan!.target('kneboy'), (92.5, 0));
    expect(store.plan!.target('rdl'), (105, 0));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('rundeoppsummeringen tåler stor skrift', (t) async {
    t.view.physicalSize = const Size(360, 1600);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    log(60, 5);
    store.finishWorkout();
    store.rounds = [
      Round('RYP Grunnprogrammet', 1, 10, DateTime(2026, 12, 1), 18, 300, 900,
          123456, const [Gain('skrabenk', 30, 36.4), Gain('kneboy', null, 90)])
    ];
    await t.pumpWidget(const App());
    await go(t, 'Trening', 'Framgang');
    await scrollTo(t, find.text('Runde 1'));
    await t.tap(find.text('Runde 1'));
    await t.pumpAndSettle();
    expect(find.text('+21 %'), findsWidgets);
    expect(find.text('30 → 36,4 kg'), findsOneWidget);
  });

  group('Turer', () {
    /// Posisjoner hvert sekund med støy, som fra en GPS. [plan] er sekunder og
    /// meter i sekundet.
    List<String> gps(List<(int, double)> plan,
        {int? start, int seed = 1, double Function(double)? height}) {
      final r = Random(seed);
      var t = start ?? 1700000000000, m = 0.0, ex = 0.0, ey = 0.0;
      final out = <String>[];
      for (final (secs, v) in plan) {
        for (var i = 0; i < secs; i++) {
          m += v;
          t += 1000;
          // Feilen driver sakte, omtrent tre meter til hver side.
          ex = ex * .97 + (r.nextDouble() - .5) * 1.2;
          ey = ey * .97 + (r.nextDouble() - .5) * 1.2;
          final a = m / 200;
          out.add('l,$t,${59.9 + (200 * sin(a) + ey) / 111195},'
              '${10.7 + (200 * cos(a) + ex) / (111195 * cos(59.9 * pi / 180))},'
              '6,${(height ?? (_) => 100)(m)}');
        }
      }
      return out;
    }

    String head(TripKind k, int start) =>
        jsonEncode({'kind': k.name, 'name': k.label, 'start': start});

    Trips run(TripKind k, List<(int, double)> plan,
        {double Function(double)? height, int seed = 1}) {
      return Trips()
        ..take([
          head(k, 1700000000000),
          ...gps(plan, height: height, seed: seed)
        ]);
    }

    setUp(() async {
      showTiles = false;
      await store.load();
      await intervals.load();
      await trips.load();
    });

    test('lengden stemmer, og å stå stille gir ikke meter', () {
      final t = run(TripKind.walk, [(600, 1.4)]);
      expect(t.meters, closeTo(840, 40));
      final still = run(TripKind.walk, [(600, 0)]);
      expect(still.meters, lessThan(60));
    });

    test('jevn fart gir ingen raske deler', () {
      for (final (k, v) in [
        (TripKind.walk, 1.4),
        (TripKind.jog, 2.6),
        (TripKind.run, 3.6),
        (TripKind.bike, 6.0)
      ]) {
        for (var seed = 0; seed < 8; seed++) {
          final t = run(k, [(1500, v)], seed: seed);
          expect(fastParts(t.points), isEmpty, reason: '$k $seed');
        }
      }
    });

    test('dragene blir funnet', () {
      for (var seed = 0; seed < 8; seed++) {
        for (final (n, work, plan) in [
          (4, 240, [
            (600, 2.4),
            for (var i = 0; i < 4; i++) ...[(240, 3.9), (180, 1.8)],
            (300, 2.2)
          ]),
          (10, 45, [
            (600, 2.4),
            for (var i = 0; i < 10; i++) ...[(45, 4.2), (15, 1.8)],
            (300, 2.2)
          ]),
          (3, 60, [
            (600, 1.4),
            for (var i = 0; i < 3; i++) ...[(60, 2.8), (120, 1.4)],
            (600, 1.4)
          ]),
        ]) {
          final t = run(TripKind.run, plan, seed: seed);
          final stored = unpackTrack(packTrack(thinned(t.points)));
          for (final p in [t.points, stored]) {
            final f = fastParts(p);
            expect(f.length, n, reason: '$work sek, $seed');
            for (final x in f) {
              expect(x.seconds, closeTo(work, 14));
            }
          }
        }
      }
    });

    test('ruten overlever lagring', () {
      final t = run(TripKind.hike, [(1200, 1.2)], height: (m) => 200 + m / 5);
      expect(climbOf(t.points), closeTo(288, 25));
      final p = thinned(t.points), s = packTrack(p);
      expect(s.length, lessThan(p.length * 9));
      final q = unpackTrack(s);
      expect(q.length, p.length);
      for (final (i, x) in q.indexed) {
        expect(metersBetween(x, p[i]), lessThan(1.5));
        expect((x.t - p[i].t).abs(), lessThan(1000));
        expect(x.gap, p[i].gap);
      }
      expect(lengthOf(q), closeTo(t.meters, t.meters * .03));
      final w = Workout('Fjelltur', DateTime(2026), [],
          end: DateTime(2026, 1, 1, 2),
          trip: Trip(TripKind.hike, t.meters, 1200, 288, s));
      final v = Workout.fromJson(jsonDecode(jsonEncode(w)));
      expect(v.trip!.points.length, p.length);
      expect(v.duration.inMinutes, 20);
    });

    test('pause, feil fra GPS-en og kuttet linje', () {
      final a = gps([(100, 2.5)]);
      final t = Trips()..take([head(TripKind.jog, 1700000000000), ...a]);
      final m = t.meters, n = t.points.length;
      // For unøyaktig, og et hopp på en kilometer.
      t.take(['l,1700000101000,59.95,10.7,80,', 'l,1700000102000,59.91,10.7,5,']);
      expect((t.meters, t.points.length), (m, n));
      t.take(['p,1700000110000']);
      expect(t.paused, isTrue);
      expect(t.seconds(), 110);
      t.take([
        'l,1700000120000,59.9,10.8,5,', // går i pausen
        'r,1700000170000',
        ...gps([(100, 2.5)], start: 1700000170000),
        'l,17000'
      ]);
      expect(t.paused, isFalse);
      expect(t.points.where((p) => p.gap).length, 2);
      expect(t.meters, closeTo(2 * m, 15));
      expect(t.seconds(DateTime.fromMillisecondsSinceEpoch(1700000270000)), 210);
    });

    test('fart og lengde skrives riktig', () {
      expect(kmFmt(854), '850 m');
      expect(kmFmt(5230), '5,23 km');
      expect(speedFmt(TripKind.jog, 1000 / 330), '5:30 min/km');
      expect(speedFmt(TripKind.walk, 1.5), '5,4 km/t');
      expect(clockFmt(6130), '1:42:10');
    });

    /// Lar svaret fra telefonen komme fram, og tegner på nytt.
    Future<void> reply(WidgetTester t) async {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 5)));
      await t.pump(const Duration(milliseconds: 100));
    }

    testWidgets('velg, start, ta pause og lagre med stor tekst', (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.pumpWidget(const App());
      await go(t, 'Trening', 'Programmer');
      await scrollTo(t, find.text('Ut på tur'));
      await t.tap(find.text('Ut på tur'));
      await t.pumpAndSettle();
      await t.tap(find.text('Jogging'));
      await t.pumpAndSettle();
      await scrollTo(t, find.text('Klokke'));
      await spin(t, 'Klokke', 2);
      await t.tap(find.text('Start jogging'));
      for (var i = 0; i < 6; i++) {
        await reply(t);
      }
      expect(trips.running && intervals.inTrip, isTrue);
      expect(find.textContaining('Leter etter GPS'), findsOneWidget);
      expect(find.text('Oppvarming'), findsOneWidget);
      final from = DateTime.now().millisecondsSinceEpoch;
      trips.take(gps([
        (300, 2.4),
        for (var i = 0; i < 4; i++) ...[(60, 4.2), (60, 1.6)]
      ], start: from));
      await t.pump(const Duration(seconds: 1));
      intervals.skip();
      intervals.skip();
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text(kmFmt(trips.meters)), findsOneWidget);
      expect(find.text('0 m'), findsNothing);
      await t.ensureVisible(find.text('Pause').last);
      await t.tap(find.widgetWithText(FilledButton, 'Pause'));
      await t.pump();
      expect(trips.paused && intervals.paused, isTrue);
      trips.take(['r,${DateTime.now().millisecondsSinceEpoch + 1}']);
      trips.resume();
      await t.pump();
      await t.ensureVisible(find.text('Avslutt'));
      await t.pump();
      await t.tap(find.text('Avslutt'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Lagre'));
      for (var i = 0; i < 6; i++) {
        await reply(t);
      }
      await t.pumpAndSettle();
      expect(find.text('Bra jobba!'), findsOneWidget);
      final w = store.history.single;
      expect(w.trip!.kind, TripKind.jog);
      expect(w.trip!.fast.length, 4);
      expect(trips.running || intervals.running || intervals.inTrip, isFalse);
      expect(
          outgoing({HealthShare.workouts: DateTime(2020)},
              DateTime.now().add(const Duration(hours: 1))).values.single['trip'],
          'jog');
      await scrollTo(t, find.text('Ferdig'));
      await t.tap(find.text('Ferdig'));
      await t.pumpAndSettle();
      await go(t, 'Trening', 'Historikk');
      expect(find.textContaining(' km, '), findsOneWidget);
      await t.tap(find.textContaining(' km, '));
      await t.pumpAndSettle();
      expect(find.byType(TripMap), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Åpne kartet'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Zoom inn'));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Intervaller', () {
    setUp(intervals.load);
    tearDown(() {
      if (intervals.running) intervals.stop(save: false);
    });

    /// Legger inn en økt som startet for [ago] sekunder siden.
    Future<void> begun(int ago, {IntervalSpec? spec, int? paused}) async {
      final from = DateTime.now().subtract(Duration(seconds: ago));
      SharedPreferences.setMockInitialValues({
        'intervall': jsonEncode({
          'spec': spec ?? IntervalSpec.presets['4 × 4 minutter'],
          'began': from.toIso8601String(),
          'from': from.toIso8601String(),
          if (paused != null)
            'paused': from.add(Duration(seconds: paused)).toIso8601String(),
        })
      });
      await store.load();
      await intervals.load();
    }

    test('delene i en 4 × 4', () {
      final s = IntervalSpec.presets['4 × 4 minutter']!;
      expect([for (final l in s.legs) l.phase.name],
          ['warm', 'work', 'rest', 'work', 'rest', 'work', 'rest', 'work', 'cool']);
      expect(s.total, (10 + 16 + 9 + 5) * 60);
      expect(s.preset, '4 × 4 minutter');
      expect(s.copy(rounds: 5).name, '5 × 4 min');
      expect(const IntervalSpec(0, 2, 90, 0, 0).legs.length, 2);
    });

    test('klokka går riktig etter at appen har vært lukket', () async {
      await begun(600 + 240 + 60);
      final (i, ms) = intervals.position()!;
      expect(i, 2); // første pause
      expect(ms, closeTo(120000, 2000));
      expect(intervals.roundsDone(), 1);
      // Hopper over pausen og et helt drag. Bare det første draget teller.
      intervals.skip();
      intervals.skip();
      expect(intervals.position()!.$1, 4);
      expect(intervals.roundsDone(), 1);
      intervals.stop(save: true);
      expect(store.history.single.intervals, (1, 240));
      expect(store.history.single.duration.inMinutes, 15);
      await store.load();
    });

    test('en økt som gikk ut mens appen var lukket, blir lagret', () async {
      await begun(3600);
      expect(intervals.running, isFalse);
      final w = store.history.single;
      expect(w.intervals, (4, 240));
      expect(w.duration.inMinutes, 40);
      expect(Workout.fromJson(jsonDecode(jsonEncode(w))).intervals, (4, 240));
      expect(outgoing({HealthShare.workouts: DateTime(2020)}, DateTime.now())
          .values.single['interval'], true);
      // Den lagres ikke en gang til.
      await intervals.load();
      expect(store.history.length, 1);
    });

    test('står stille når den er stoppet', () async {
      await begun(5000, paused: 700);
      expect(intervals.paused, isTrue);
      expect(intervals.position()!.$1, 1);
      intervals.resume();
      expect(intervals.position()!.$2, closeTo(140000, 2000));
      intervals.pause();
      intervals.stop(save: true);
      expect(store.history, isEmpty); // ingen drag ble fullført
    });

    testWidgets('sett opp, kjør og lagre', (t) async {
      t.view.physicalSize = const Size(360, 1400);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.pumpWidget(const App());
      await go(t, 'Trening', 'Programmer');
      await scrollTo(t, find.text('Intervaller'));
      await t.tap(find.text('Intervaller'));
      await t.pumpAndSettle();
      expect(find.text('Start, 40 min'), findsOneWidget);
      await spin(t, 'Antall drag', 2);
      expect(find.text('Eget'), findsOneWidget);
      await t.tap(find.textContaining('Start, '));
      await t.pump();
      expect(find.text('Oppvarming'), findsOneWidget);
      expect(find.text('Arbeid, 4 min'), findsOneWidget);
      for (var n = 0; n < 2; n++) {
        await t.tap(find.text('Hopp til neste'));
        await t.pump();
      }
      expect(find.text('Drag 1 av 3 er ferdig'), findsOneWidget);
      // Klokka på skjermen følger tiden.
      intervals.advance(const Duration(seconds: 30));
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('2:30'), findsOneWidget);
      await t.tap(find.text('Stopp klokka'));
      await t.pump();
      expect(find.text('Stoppet'), findsOneWidget);
      await t.tap(find.text('Avslutt økta'));
      await t.pumpAndSettle();
      expect(find.textContaining('ingenting blir lagret'), findsOneWidget);
      await t.tap(find.text('Avslutt'));
      await t.pumpAndSettle();
      expect(intervals.running, isFalse);
      expect(find.textContaining('Start, '), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Ukesrapport', () {
    test('ukenummer og søndager', () {
      expect(weekNumber(DateTime(2026, 12, 28)), 53);
      expect(weekNumber(DateTime(2027, 1, 4)), 1);
      expect(weekNumber(DateTime(2024, 12, 30)), 1);
      expect(reportWeek(DateTime(2026, 12, 27, 9)), DateTime(2026, 12, 21));
      expect(reportWeek(DateTime(2026, 12, 28, 9)), DateTime(2026, 12, 21));
      final r = reportReminders(DateTime(2026, 12, 27, 19));
      expect([for (final x in r) x.at], [
        DateTime(2027, 1, 3, 18),
        DateTime(2027, 1, 10, 18),
        DateTime(2027, 1, 17, 18),
      ]);
      expect(r.first.toJson()['open'], 'rapport');
    });

    test('regner ut uka', () {
      final m = DateTime(2026, 12, 14);
      DateTime at(int day, int hour) => DateTime(2026, 12, 14 + day, hour);
      store.addWorkout(Workout('Styrke', at(1, 17), [
        WorkoutEx('benk', 5, 60, [SetLog(kg: 60, reps: 5, done: true)])
      ], end: at(1, 18)));
      store.addWorkout(
          Workout('4 × 4', at(6, 23), [], end: at(7, 0), intervals: (4, 240)));
      store.addWorkout(Workout('Neste uke', at(7, 1), [], end: at(7, 2)));
      final f = WeekFacts(m, {
        HealthKind.sleep: [
          // Natt til mandag hører til denne uka.
          Reading(at(-1, 23), [7], end: at(0, 6)),
          Reading(at(2, 23), [8], end: at(3, 7)),
          Reading(at(6, 23), [5], end: at(7, 4)),
        ],
        HealthKind.weight: [Reading(at(0, 7), [82]), Reading(at(6, 7), [81])],
      });
      expect((f.sessions, f.minutes, f.sets, f.rounds, f.kg),
          (2, 120, 1, 4, 300));
      expect((f.sleep, f.nights), (7.5, 2));
      expect((f.weight, f.weighings), (81.5, 2));
      expect((f.kcal, f.steps), (null, null));
    });

    testWidgets('siden viser uka og kan bla', (t) async {
      t.view.physicalSize = const Size(360, 1400);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final monday = reportWeek(DateTime.now());
      for (var n = 0; n < 3; n++) {
        final s = monday.add(Duration(days: n, hours: 12));
        store.addWorkout(Workout('Økt', s, [
          WorkoutEx('benk', 5, 60, [SetLog(kg: 60, reps: 5, done: true)])
        ], end: s.add(const Duration(minutes: 50))));
      }
      await t.pumpWidget(const App());
      await scrollTo(t, find.text('Ukesrapport'));
      await t.tap(find.text('Ukesrapport'));
      await t.pumpAndSettle();
      expect(find.text('Uke ${weekNumber(monday)}'), findsWidgets);
      expect(find.text('3 av 3 økter'), findsOneWidget);
      expect(find.text('Ukesmålet er nådd'), findsOneWidget);
      expect(find.text('+3 økter fra uka før'), findsOneWidget);
      await t.tap(find.byTooltip('Uka før'));
      await t.pumpAndSettle();
      expect(find.text('0 av 3 økter'), findsOneWidget);
      await t.tap(find.byType(CupertinoSwitch));
      await t.pumpAndSettle();
      await store.load();
      expect(store.reportReminder, isFalse);
    });
  });

  group('Telefonen', () {
    final now = DateTime(2026, 12, 28, 12); // mandag

    test('påminnelser på treningsdagene', () {
      expect(trainReminders(now), isEmpty);
      store.setTraining(days: {1, 4}, at: 16 * 60 + 30);
      var r = trainReminders(now);
      expect(r.length, 16);
      expect(r.first.at, DateTime(2026, 12, 28, 16, 30));
      expect(r[1].at, DateTime(2026, 12, 31, 16, 30));
      expect(r.first.text, 'Klar for en økt?');
      // Har man trent i dag, kommer den neste først torsdag.
      store.addWorkout(Workout('Økt', DateTime(2026, 12, 28, 8), [],
          end: DateTime(2026, 12, 28, 9)));
      r = trainReminders(now);
      expect(r.first.at, DateTime(2026, 12, 31, 16, 30));
      // Stille i hvileuka.
      store.createRyp(Ryp.grunn);
      expect(trainReminders(now).first.text,
          'Neste økt er RYP Grunnprogrammet, uke 1.');
      store.plan!
        ..done = 18
        ..ended = DateTime(2026, 12, 28, 9);
      expect(trainReminders(now).first.at, DateTime(2027, 1, 4, 16, 30));
    });

    test('valgte dager lagres', () async {
      store.setTraining(days: {2, 6}, at: 400);
      await store.load();
      expect((store.trainDays, store.trainAt).toString(), '({2, 6}, 400)');
    });

    test('teksten på widgeten', () {
      expect(widgetText(now)['button'], 'Åpne');
      store.createRyp(Ryp.grunn);
      store.plan!.done = 7;
      expect(widgetText(now), {
        'title': 'RYP Grunnprogrammet',
        'text': 'Uke 3, økt 2 av 3',
        'button': 'Start'
      });
      store.startPlanWorkout();
      expect(widgetText(now)['button'], 'Fortsett');
      store.discardWorkout();
      store.plan!
        ..done = 18
        ..ended = DateTime(2026, 12, 27);
      expect(widgetText(now)['text'], 'Til 3. jan');
      expect(widgetText(DateTime(2027, 1, 5))['text'], 'Velg en økt');
    });

    testWidgets('kopien lagres når den skal, og feil vises', (t) async {
      t.view.physicalSize = const Size(360, 3600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const channel = MethodChannel('treningsapp/native');
      final written = <Map>[];
      var fail = false;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
          (call) async {
        switch (call.method) {
          case 'pickFolder':
            return {'uri': 'content://mappe', 'name': 'Kopier'};
          case 'writeBackup':
            if (fail) throw PlatformException(code: 'fil');
            written.add(call.arguments as Map);
        }
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));
      await backup.load();
      await backup.runIfDue();
      expect(written, isEmpty);

      await t.pumpWidget(const App());
      await t.tap(find.byTooltip('Innstillinger'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Velg mappe'));
      await t.tap(find.text('Velg mappe'));
      await t.pumpAndSettle();
      expect(find.text('Mappe: Kopier'), findsOneWidget);
      expect(find.textContaining('Sist lagret i dag'), findsOneWidget);
      expect(written.single['name'],
          matches(r'^Treningsappen-\d{4}-\d{2}-\d{2}\.json$'));
      expect(store.import(written.single['text']), isTrue);

      // Ikke på nytt før det er gått en uke.
      await backup.runIfDue();
      expect(written.length, 1);
      final last = backup.last!;
      expect(backup.due(last.add(const Duration(days: 6))), isFalse);
      expect(backup.due(last.add(const Duration(days: 7))), isTrue);

      fail = true;
      await t.ensureVisible(find.text('Lagre en kopi nå'));
      await t.tap(find.text('Lagre en kopi nå'));
      await t.pumpAndSettle();
      expect(find.textContaining('Velg mappen på nytt'), findsOneWidget);
      expect(backup.last, last);

      // Uleselige data skal aldri bli en kopi.
      fail = false;
      store.unreadable = true;
      await backup.run();
      expect(written.length, 1);
      store.unreadable = false;

      await t.ensureVisible(find.text('Torsdag'));
      await t.tap(find.text('Torsdag'));
      await t.pumpAndSettle();
      expect(store.trainDays, {4});
      expect(find.text('17:00'), findsOneWidget);
      await t.ensureVisible(find.text('Slå av'));
      await t.tap(find.text('Slå av'));
      await t.pumpAndSettle();
      await backup.load();
      expect(backup.on, isFalse);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Kalkulator', () {
    final born = DateTime.now().year - 40;
    final man = Needs(born: born, height: 180, ownWeight: 90);

    test('regner etter Mifflin-St Jeor', () {
      expect(man.resting, 1830); // 900 + 1125 - 200 + 5
      expect(man.burned, closeTo(2516.25, .01));
      expect(man.kcal, 1970); // 550 under
      expect(man.weekly, closeTo(-.5, .01));
      // 2 kg i uka er 2200 kcal om dagen, men aldri under 1500.
      expect(man.copy(pace: 1000).kcal, 1500);
      expect(man.copy(pace: 2000).limited, isTrue);
      final big = man.copy(ownWeight: () => 160, active: Active.very, pace: 2000);
      expect(big.kcal, 2160);
      expect(big.weekly, closeTo(-2, .01));
      expect(big.limited, isFalse);
      expect(man.copy(aim: Aim.up, pace: 2000).weekly, closeTo(2, .01));
      expect(man.copy(male: false).resting, 1664);
      expect(man.copy(aim: Aim.muscle).kcal, 2770);
      expect(man.copy(aim: Aim.up, pace: 250).kcal, 2790);
      expect(man.protein, 162);
      expect(man.copy(aim: Aim.up).protein, 144);
    });

    test('er trygg for alle kombinasjoner', () {
      for (final male in [true, false]) {
        for (final age in [18, 50, 95]) {
          for (final h in [140, 175, 215]) {
            for (final w in [35.0, 60.0, 120.0, 250.0]) {
              for (final aim in Aim.values) {
                for (final a in Active.values) {
                  final n = Needs(
                      male: male,
                      born: DateTime.now().year - age,
                      height: h,
                      ownWeight: w,
                      aim: aim,
                      active: a,
                      pace: 2000);
                  expect(n.carbs, greaterThan(0));
                  expect(n.protein * 4 + n.carbs * 4 + n.fat * 9,
                      closeTo(n.kcal, 5));
                  if (aim == Aim.down) {
                    expect(
                        n.kcal,
                        greaterThanOrEqualTo(
                            min(n.burned - 6, male ? 1500 : 1200)));
                    if (n.tooLight) expect(n.kcal, closeTo(n.burned, 6));
                  } else {
                    expect(n.kcal, greaterThan(n.burned));
                  }
                }
              }
            }
          }
        }
      }
    });

    test('vitaminer følger alder og kjønn', () {
      String iron(bool male, int age) =>
          Needs(male: male, born: DateTime.now().year - age)
              .vitamins
              .firstWhere((v) => v.$1 == 'Jern')
              .$2;
      expect([iron(true, 40), iron(false, 40), iron(false, 60), iron(false, 80)],
          ['9 mg', '15 mg', '8 mg', '7 mg']);
    });

    testWidgets('velg mål og bruk det i dagboka', (t) async {
      t.view.physicalSize = const Size(360, 5000);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      store.addEaten(Eaten(today(),
          const Food('Kjøtt', 'x', kcal: 200, protein: 20, carbs: 0, fat: 10),
          500));
      await t.pumpWidget(const App());
      await go(t, 'Mat', 'Dagbok');
      await t.tap(find.text('Kalkulator'));
      await t.pumpAndSettle();
      await spin(t, 'Mål', 1);
      expect(find.text('Tempo'), findsNothing);
      await spin(t, 'Vekt', 90 - 35);
      await spin(t, 'Mål', 0);
      await spin(t, 'Tempo', 5);
      expect(find.text('2 kg i uka'), findsOneWidget);
      expect(find.textContaining('går ikke under 1500 kcal'), findsOneWidget);
      expect(find.textContaining('snakk med legen først'), findsOneWidget);
      await spin(t, 'Mål', 1);
      await t.tap(find.text('Bruk som mål i matdagboka'));
      await t.pumpAndSettle();
      expect(store.needs!.aim, Aim.muscle);
      // Senere endringer følger med.
      await spin(t, 'Mål', 0);
      expect(store.needs!.aim, Aim.down);
      await store.load();
      expect((store.needs!.weight, store.needs!.aim), (90, Aim.down));
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Mål: ned i vekt'), findsOneWidget);
      expect(find.text('${store.needs!.protein - 100} g igjen'), findsOneWidget);
      await t.tap(find.text('Mål: ned i vekt'));
      await t.pumpAndSettle();
      await t.tap(find.text('Fjern målet'));
      await t.pumpAndSettle();
      await store.load();
      expect(store.needs, isNull);
    });
  });

  group('Ukemeny', () {
    late Map<String, Food> foods;
    setUpAll(() {
      final t = FoodTable.parse(File('assets/mat.json').readAsStringSync());
      foods = {for (final f in t.foods) f.name: f};
    });

    test('alle matvarer finnes og har tall', () {
      for (final d in dishes) {
        for (final p in d.parts) {
          final f = foods[p.food];
          expect(f, isNotNull, reason: p.food);
          expect([f!.kcal, f.protein, f.carbs, f.fat], everyElement(isNotNull),
              reason: p.food);
        }
      }
      expect({for (final d in dishes) (d.slot, d.name)}.length, dishes.length);
    });

    test('treffer målet hele året', () {
      for (final n in [
        null,
        const Needs(height: 180, ownWeight: 90),
        const Needs(male: false, height: 165, ownWeight: 60),
        const Needs(height: 180, ownWeight: 120, pace: 2000),
        const Needs(height: 180, ownWeight: 80, aim: Aim.muscle),
        const Needs(
            height: 190, ownWeight: 90, aim: Aim.up, active: Active.very),
      ]) {
        for (var i = 0; i < 366; i++) {
          final m = menuFor(DateTime(2027, 1, 1 + i), foods, n);
          expect(m.map((m) => m.dish.slot), Slot.values);
          expect(m.fold(0.0, (a, m) => a + m.kcal) / (n?.kcal ?? standardKcal),
              closeTo(1, .12));
          expect(
              m.fold(0.0, (a, m) => a + m.protein) /
                  (n?.protein ?? standardProtein),
              greaterThan(.75));
        }
      }
    });

    test('hver diett har egne retter som holder reglene', () {
      for (final diet in DietPlan.values) {
        final pool = dishesFor(diet);
        for (final s in Slot.values) {
          final names = [for (final d in pool) if (d.slot == s) d.name];
          expect(names.length, greaterThanOrEqualTo(s == Slot.dinner ? 7 : 4),
              reason: '$diet $s');
          expect(names.toSet().length, names.length);
        }
        for (final d in pool) {
          for (final p in d.parts) {
            final f = foods[p.food];
            expect([f?.kcal, f?.protein, f?.carbs, f?.fat],
                everyElement(isNotNull),
                reason: p.food);
            if (diet == DietPlan.vegetarian || diet == DietPlan.vegan) {
              expect(f!.group, isNot(anyOf('Kjøtt og fjørfe', 'Fisk og skalldyr')),
                  reason: '${d.name}: ${p.food}');
            }
            if (diet == DietPlan.vegan) {
              expect(f!.group, isNot(anyOf('Meieriprodukter', 'Egg')),
                  reason: '${d.name}: ${p.food}');
              expect(p.food, isNot(matches('(Smør|melk, uten|Honning)')));
            }
          }
        }
      }
    });

    test('lavkarbo holder seg under grensen hver dag', () {
      store.diet = DietPlan.lowCarb;
      for (final limit in carbLimits) {
        store.carbLimit = limit;
        for (final base in [
          null,
          const Needs(male: false, height: 165, ownWeight: 60),
          const Needs(height: 180, ownWeight: 90),
          const Needs(
              height: 190, ownWeight: 90, aim: Aim.up, active: Active.very),
        ]) {
          final n = base?.copy(diet: DietPlan.lowCarb, carbLimit: limit);
          if (n != null) {
            expect(n.carbs, limit);
            expect(n.protein * 4 + n.carbs * 4 + n.fat * 9, closeTo(n.kcal, 6));
          }
          for (var i = 0; i < 366; i++) {
            final m = menuFor(DateTime(2027, 1, 1 + i), foods, n);
            expect(m.fold(0.0, (a, m) => a + m.carbs), lessThan(limit),
                reason: '$limit g, ${m[3].dish.name}, ${n?.kcal}');
          }
        }
      }
    });

    test('underskudd og tempo er samme valg', () {
      final n = Needs(born: DateTime.now().year - 40, height: 180, ownWeight: 90);
      expect(n.copy(pace: paceOf(300)).kcal, 2220); // 2516 - 300
      expect([for (final k in [100, 550, 2200]) kcalOf(paceOf(k))],
          [100, 550, 2200]);
      final up = n.copy(aim: Aim.up).withDiet(DietPlan.deficit);
      expect(up.aim, Aim.down);
      expect(up.withAim(Aim.muscle).diet, DietPlan.balanced);
    });

    testWidgets('velg diett, underskudd og grense for karbohydrat', (t) async {
      t.view.physicalSize = const Size(360, 5000);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.runAsync(loadFoods);
      await t.pumpWidget(const App());
      await go(t, 'Mat', 'Dagbok');
      await t.tap(find.text('Ukemeny'));
      await t.pumpAndSettle();
      // Uten mål virker dietten likevel på menyen.
      await t.tap(find.text('Vanlig'));
      await t.pumpAndSettle();
      await t.tap(find.text('Lavkarbo'));
      await t.pumpAndSettle();
      expect(store.diet, DietPlan.lowCarb);
      expect(find.text('Under 20 g'), findsOneWidget);
      expect(find.text(dishFor(today(), Slot.dinner).name), findsOneWidget);
      expect(
          dishesFor(DietPlan.lowCarb), contains(dishFor(today(), Slot.dinner)));
      await spin(t, 'Karbohydrat', 3);
      expect(store.carbLimit, 40);
      await t.tap(find.text('Åpne kalkulatoren'));
      await t.pumpAndSettle();
      await spin(t, 'Underskudd', 6); // 100, 150 … 400
      expect(find.text('400 kcal'), findsOneWidget);
      expect(find.text('0,36 kg i uka'), findsOneWidget);
      expect(find.text('Under 40 g'), findsNWidgets(2));
      await t.tap(find.text('Bruk som mål i matdagboka'));
      await t.pumpAndSettle();
      await store.load();
      expect((store.needs!.diet, store.needs!.carbLimit, kcalOf(store.needs!.pace)),
          (DietPlan.lowCarb, 40, 400));
      await t.pageBack();
      await t.pumpAndSettle();
      // Fra menyen endres målet også.
      await spin(t, 'Underskudd', 8);
      expect(kcalOf(store.needs!.pace), 500);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('0 av høyst 40 g'), findsOneWidget);
    });

    test('neste uke har andre middager', () {
      List<String> week(int from) => [
            for (var i = 0; i < 7; i++)
              dishFor(DateTime(2027, 3, from + i), Slot.dinner).name
          ];
      expect(week(1).toSet().length, 7);
      expect(week(1).toSet().intersection(week(8).toSet()), isEmpty);
    });

    testWidgets('bla, bytt rett og legg i dagboka', (t) async {
      t.view.physicalSize = const Size(360, 6000);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.runAsync(loadFoods);
      await t.pumpWidget(const App());
      await go(t, 'Mat', 'Dagbok');
      await t.tap(find.text('Ukemeny'));
      await t.pumpAndSettle();
      expect(find.text('Denne uka'), findsOneWidget);
      final first = dishFor(today(), Slot.dinner).name;
      await t.tap(find.text(first));
      await t.pumpAndSettle();
      final all = [for (final d in dishes) if (d.slot == Slot.dinner) d.name];
      final to = (all.indexOf(first) + 5) % all.length;
      await t.tap(find.text('Bytt rett'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'finnes ikke');
      await t.pumpAndSettle();
      expect(find.text('Ingen retter passer til søket.'), findsOneWidget);
      await t.enterText(find.byType(TextField), all[to].toUpperCase());
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ListTile, all[to]));
      await t.pumpAndSettle();
      expect(find.text(all[to]), findsOneWidget);
      await store.load();
      expect(dishFor(today(), Slot.dinner).name, all[to]);
      final meal = menuFor(today(), foods, null)[3];
      await t.tap(find.text('Legg i dagboka'));
      await t.pumpAndSettle();
      expect(store.eaten.length, meal.servings.length);
      expect(
          store.eaten.fold<double>(
              0, (a, e) => a + e.food.kcal! * e.grams / 100),
          closeTo(meal.kcal, .01));
      // Dager som kommer kan ikke legges i dagboka.
      await t.tap(find.byTooltip('Neste uke'));
      await t.pumpAndSettle();
      expect(find.text('Neste uke'), findsOneWidget);
      final next = today().add(Duration(days: 8 - today().weekday, hours: 2));
      await t.tap(find.text(dishFor(next, Slot.lunch).name));
      await t.pumpAndSettle();
      expect(find.byType(MealPage), findsOneWidget);
      expect(find.text('Legg i dagboka'), findsNothing);
    });
  });

  group('RYP', () {
    /// Fullfører neste økt og gir vekt, reps og antall sett for [id].
    (double?, int?, int) run(String id, {void Function(WorkoutEx)? change}) {
      store.startPlanWorkout();
      final e = store.active!.exs.firstWhere((e) => e.exId == id);
      final r = (e.sets.first.kg, e.sets.first.reps, e.sets.length);
      change?.call(e);
      for (final s in store.active!.exs.expand((e) => e.sets)) {
        s.done = true;
      }
      store.finishWorkout();
      return r;
    }

    test('prosentene følger heftet', () {
      expect(Ryp.values.map((r) => r.percent.length), everyElement(18));
      // Eksempelet fra TN: 70 kg gir 53 kg sist i uke 1 og 98 kg sist i uke 6.
      expect(70 * Ryp.grunn.factor(2), closeTo(52.5, .01));
      expect(70 * Ryp.grunn.factor(17), closeTo(98, .01));
      expect([for (var s = 0; s < 18; s += 3) Ryp.grunn.reps(s)],
          [15, 10, 10, 5, 5, 5]);
      for (final r in Ryp.values) {
        for (final x in r.rows) {
          expect(store.ex(x.exId).kind, Kind.vekt);
          expect(store.ex(x.exId).muscle, x.muscle);
        }
      }
    });

    test('hele runden, hvileuke og neste runde', () async {
      store.createRyp(Ryp.grunn);
      store.setTest('kneboy', 100);
      store.setTest('bicepscurl', 17.5);
      final seen = <(double?, int?, int)>[];
      for (var i = 0; i < 18; i++) {
        expect(store.plan!.week, i ~/ 3 + 1);
        seen.add(run('kneboy'));
        if (i == 8) await store.load();
      }
      expect(seen.take(4), [(65, 15, 2), (70, 15, 2), (75, 15, 2), (80, 10, 2)]);
      expect(seen[8], (105, 10, 2));
      expect(seen[9], (100, 5, 3)); // to sett og droppsett
      expect(seen.last, (140, 5, 3));
      await store.load();
      final p = store.plan!;
      expect((p.finished, p.ended != null, p.weights['kneboy']), (true, true, 100));

      store.nextRound(raise: true);
      expect(store.plan!.round, 2);
      expect(store.plan!.tests['kneboy'], 105);
      expect(store.plan!.tests['bicepscurl'], 19);
      expect((store.plan!.done, store.plan!.ended), (0, null));
      // Vektene følger med til en variant med samme test, men ikke til Idrett.
      store.createRyp(Ryp.ekstrem);
      expect(store.plan!.tests, {'kneboy': 105});
      store.createRyp(Ryp.idrett);
      expect(store.plan!.tests, isEmpty);
      store.setTest('benk', 100);
      expect([for (var i = 0; i < 4; i++) run('benk')],
          [(100, 4, 4), (100, 4, 4), (100, 4, 4), (105, 4, 4)]);
      store.nextRound(raise: null);
      expect(store.plan!.weights, isEmpty);
    });

    test('droppsett, oppvarming og for tungt', () async {
      store.createRyp(Ryp.ekstrem);
      store.setTest('kneboy', 100);
      store.plan!.done = 15;
      store.save();
      expect(store.plan!.warmup(store.ex('kneboy')), [(80, 5), (95, 3), (110, 3)]);
      expect(store.plan!.warmup(store.ex('arnold')), isEmpty);
      store.startPlanWorkout();
      var e = store.active!.exs.first;
      expect([for (final s in e.sets) (s.kg, s.reps, s.drop)],
          [for (var i = 0; i < 4; i++) (135, 5, false), (80, 12, true)]);
      store.lower(e, 100);
      expect([for (final s in e.sets) s.kg], [100, 100, 100, 100, 60]);
      await store.load();
      e = store.active!.exs.first;
      expect(e.sets.last.drop, isTrue);
      e.sets.first.done = true;
      store.finishWorkout();
      // 100 kg var 135 %, så neste økt er på 140 % av det nye utgangspunktet.
      expect(store.plan!.target('kneboy'), (102.5, 0));

      // Vanlige økter bruker ikke RYP-vektene.
      store.startWorkout('Vanlig', [ProgramItem('kneboy', 3, 12, 60)]);
      expect(store.active!.exs.single.sets.map((s) => (s.kg, s.drop)),
          everyElement((100, false)));
    });

    test('uten starttest gir første vekt utgangspunktet', () {
      store.createRyp(Ryp.grunn);
      expect(run('nedtrekk', change: (e) => e.sets.first.kg = 65).$1, isNull);
      expect(store.plan!.target('nedtrekk'), (70, 0));
    });

    test('byttet øvelse følger raden til muskelgruppa', () {
      store.createRyp(Ryp.grunn);
      store.plan!.days.single.items[2]
        ..exId = 'benk'
        ..slot = null; // satt opp i 1.21.0
      store.plan!.done = 9;
      final i = store.plan!.next.items[2];
      expect((i.sets, i.reps, store.plan!.drops(store.ex('benk'))), (3, 5, true));
      store.resetPlan();
      expect((store.plan!.ryp, store.plan!.done), (Ryp.grunn, 0));
    });

    test('valgfri øvelse beholder egne sett og følger repsene', () async {
      final items = rypItems(Ryp.grunn);
      // Kroppsvekt til vekt fra en annen muskelgruppe: raden følger plassen.
      items[2].swap(store.ex('hipthrust'), Ryp.grunn);
      items.add(rypExtra(store.ex('tahev'), Ryp.grunn)..sets = 4);
      store.createRyp(Ryp.grunn, items);
      store.plan!.done = 12;
      store.save();
      await store.load();
      final n = store.plan!.next.items;
      expect((n[2].exId, n[2].sets, n[2].reps), ('hipthrust', 3, 5));
      expect((n.last.exId, n.last.sets, n.last.reps), ('tahev', 4, 5));
      expect(store.plan!.drops(store.ex('hipthrust')), isTrue);
      expect(store.plan!.drops(store.ex('tahev')), isFalse);
      store.setTest('hipthrust', 100);
      store.setTest('tahev', 100);
      expect(store.plan!.warmup(store.ex('hipthrust')).length, 2);
      expect(store.plan!.warmup(store.ex('tahev')), isEmpty);
    });

    testWidgets('bytt, fjern og legg til øvelser i oppsettet', (t) async {
      t.view.physicalSize = const Size(360, 2200);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.pumpWidget(const App());
      await go(t, 'Trening');
      await t.tap(find.text('Sett opp'));
      await t.pumpAndSettle();
      expect(find.text('Tilbakestill'), findsNothing);
      Future<void> menu(String ex, String choice) async {
        await scrollTo(t, find.byTooltip('Valg for $ex'));
        await t.tap(find.byTooltip('Valg for $ex'));
        await t.pumpAndSettle();
        await t.tap(find.text(choice));
        await t.pumpAndSettle();
      }

      Future<void> pick(String name) async {
        await t.enterText(find.byType(TextField), name);
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(ListTile, name));
        await t.pumpAndSettle();
      }

      await menu('Skråbenk med manualer', 'Bytt øvelse');
      await pick('Benkpress');
      expect(find.textContaining('For skråbenk'), findsOneWidget);
      await menu('Nedtrekk', 'Fjern øvelsen');
      await scrollTo(t, find.text('Legg til valgfri øvelse'));
      await t.tap(find.text('Legg til valgfri øvelse'));
      await t.pumpAndSettle();
      await pick('Tåhev');
      expect(find.textContaining('Valgfri, '), findsOneWidget);
      // Samme øvelse to ganger går ikke.
      await t.tap(find.text('Legg til valgfri øvelse'));
      await t.pumpAndSettle();
      await pick('Tåhev');
      expect(find.text('Tåhev er allerede i programmet.'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.tap(find.text('Videre til starttesten'));
      await t.pumpAndSettle();
      expect(store.plan!.days.single.items.map((i) => i.exId), [
        'kneboy', 'rdl', 'benk', 'roing', 'arnold', 'bicepscurl', 'triceps', //
        'situps', 'tahev'
      ]);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('bytt øvelse i et program som er i gang', (t) async {
      t.view.physicalSize = const Size(360, 2600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      store.createRyp(Ryp.ekstrem);
      await t.pumpWidget(const App());
      await go(t, 'Trening');
      await t.tap(find.byTooltip('Valg for RYP Ekstrem Muskelvekst'));
      await t.pumpAndSettle();
      await t.tap(find.text('Rediger øvelsene'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bytt').first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Beinpress');
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ListTile, 'Beinpress'));
      await t.pumpAndSettle();
      await t.tap(find.text('Lagre'));
      await t.pumpAndSettle();
      final i = store.plan!.days.single.items.first;
      expect((i.exId, i.slot, i.rypSets(Ryp.ekstrem, 9)), ('beinpress', 'kneboy', 4));
      await t.pumpWidget(const SizedBox());
    });

    test('foreslår lettere vekt når reps mangler', () async {
      store.createRyp(Ryp.grunn);
      store.setTest('kneboy', 100);
      store.plan!.done = 7; // 100 kg × 10, neste er 105 × 10
      Workout run(int reps) {
        store.startPlanWorkout();
        for (final s in store.active!.exs.first.sets) {
          s
            ..done = true
            ..reps = reps;
        }
        store.finishWorkout();
        return store.history.last;
      }

      // 100 × 7 tilsier 92,5 kg på 10 reps.
      final e = run(7).exs.first;
      expect(store.plan!.ease(e), (105, 92.5));
      store.ease('kneboy', 92.5);
      expect(store.plan!.target('kneboy'), (92.5, 0));
      // Alt klart: ikke noe forslag.
      expect(store.plan!.ease(run(10).exs.first), isNull);
      // Neste økt har 5 reps og er lettere enn det man klarte.
      store.setTest('kneboy', 100);
      store.plan!.done = 8;
      expect(store.plan!.ease(run(9).exs.first), isNull);
      // Aldri mer enn 20 % ned.
      store.setTest('kneboy', 100);
      store.plan!.done = 7;
      expect(store.plan!.ease(run(1).exs.first), (105, 82.5));
      // Siste økt i runden har ingen neste.
      store.plan!.done = 17;
      expect(store.plan!.ease(run(1).exs.first), isNull);
    });

    test('oppvarmingen er med i økta, men ikke i historikken', () async {
      store.createRyp(Ryp.grunn);
      store.setTest('kneboy', 100);
      store.plan!.done = 15;
      store.save();
      store.startPlanWorkout();
      await store.load();
      final e = store.active!.exs.first;
      expect([for (final s in e.warmup) (s.kg, s.reps)],
          [(75, 5), (90, 3), (105, 3)]);
      e.warmup.first.done = true;
      store.lower(e, 104); // 80 % av 130
      expect([for (final s in e.warmup) s.kg], [75, 72.5, 85]);
      e.sets.first.done = true;
      store.finishWorkout();
      expect(store.history.last.exs.single.warmup, isEmpty);
      expect(store.history.last.volume, 104 * 5);
    });

    test('runden oppsummeres og lagres', () async {
      store.createRyp(Ryp.grunn);
      store.setTest('kneboy', 100);
      for (var i = 0; i < 18; i++) {
        run('kneboy');
      }
      await store.load();
      final r = store.rounds.single;
      expect((r.round, r.sessions, r.testReps), (1, 18, 10));
      expect(r.volume, greaterThan(20000));
      final g = r.gains.firstWhere((g) => g.exId == 'kneboy');
      // 140 × 5 tilsier 122,5 kg på 10 reps.
      expect(g.from, 100);
      expect(g.to, closeTo(122.5, .01));
      expect(g.percent, closeTo(22.5, .01));
      store.nextRound(raise: true);
      expect(store.rounds.length, 1);
    });

    testWidgets('sett opp, tren og ta hvileuke', (t) async {
      t.view.physicalSize = const Size(360, 1600);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.pumpWidget(const App());
      await go(t, 'Trening');
      await t.tap(find.text('Sett opp'));
      await t.pumpAndSettle();
      for (var i = 3; i >= 0; i--) {
        await spin(t, 'Program', i);
        expect(find.text(Ryp.values[i].title), findsOneWidget);
      }
      await t.tap(find.text('Videre til starttesten'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, '100');
      await t.pump();
      expect(find.text('Først: 65 kg × 15'), findsOneWidget);
      expect(find.text('Sist: 140 kg × 5'), findsOneWidget);
      await scrollTo(t, find.text('Ferdig'));
      await t.tap(find.text('Ferdig'));
      await t.pumpAndSettle();
      expect(find.text('Uke 1 av 6'), findsOneWidget);
      expect(find.text('65 kg'), findsOneWidget);
      expect(find.text('2 sett × 15 reps'), findsWidgets);
      store.plan!.done = 17;
      store.save();
      await t.pumpAndSettle();
      expect(find.text('140 kg'), findsOneWidget);
      expect(find.text('+ droppsett til slutt'), findsWidgets);
      await t.tap(find.text('Start neste økt'));
      await t.pumpAndSettle();
      expect(find.textContaining('140 % av 10-repsvekten'), findsOneWidget);
      expect(find.text('75 kg × 5'), findsOneWidget);
      expect(find.text('105 kg × 3'), findsOneWidget);
      // Skivene gjelder settet som står for tur, først oppvarmingen.
      expect(find.text('Skiver per side, 75 kg'), findsOneWidget);
      await t.tap(find.byTooltip('Fullfør oppvarming 1').first);
      await t.pump();
      expect(store.restEnd, isNull);
      expect(find.text('D'), findsWidgets);
      // Ingen hvile før droppsettet.
      await t.tap(find.byTooltip('Fullfør sett 1').first);
      await t.pump();
      expect(store.restEnd, isNotNull);
      await t.tap(find.byTooltip('Fullfør sett 2').first);
      await t.pump();
      expect(store.restEnd, isNull);
      await t.pumpWidget(const SizedBox());
      store.finishWorkout();
      await t.pumpWidget(const App());
      await go(t, 'Trening');
      expect(find.text('Hvileuke'), findsOneWidget);
      await t.tap(find.text('Start runde 2'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Ferdig'));
      await t.pumpAndSettle();
      expect(find.textContaining('runde 2'), findsOneWidget);
      expect(store.plan!.tests['kneboy'], 105);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Health', () {
    const channel = MethodChannel('treningsapp/health');
    late List<MethodCall> calls;
    late Set<String> reads, writes, deny;
    late Map<String, Object> answer;
    PlatformException? writeError;

    void mock(Future<Object?>? Function(MethodCall)? h) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, h);
    List<Map> sent(String what) => [
          for (final c in calls)
            if (c.method == 'write') ...(c.arguments[what] as List).cast<Map>()
        ];

    setUp(() async {
      calls = [];
      reads = {};
      writes = {};
      deny = {};
      answer = {};
      writeError = null;
      mock((c) async {
        calls.add(c);
        final a = c.arguments;
        switch (c.method) {
          case 'status':
            return 'ok';
          case 'granted':
            return {'read': reads.toList(), 'write': writes.toList()};
          case 'ask':
            reads = <String>{...a['read']}.difference(deny);
            writes = <String>{...a['write']}.difference(deny);
            return true;
          case 'read':
            return {
              'data': {
                for (final t in a['types'])
                  if (reads.contains(t)) t: answer[t] ?? []
              },
              'failed': <String>[]
            };
          case 'session':
            return {'km': 5.2, 'avg': 141.0};
          case 'write':
            if (writeError case final e?) throw e;
            return null;
        }
        return null;
      });
      await health.load();
    });
    tearDown(() async {
      mock(null);
      SharedPreferences.setMockInitialValues({});
      await health.load();
    });

    int ms(DateTime d) => d.millisecondsSinceEpoch;
    void eat(num grams) => store.addEaten(Eaten(
        today(), const Food('Egg', 'Egg', kcal: 140, protein: 12.0), grams));

    test('bare det som er valgt, hentes, og valget huskes', () async {
      await health.choose({HealthKind.sleep, HealthKind.steps}, {});
      expect(health.kinds, [HealthKind.steps, HealthKind.sleep]);
      expect(calls.lastWhere((c) => c.method == 'read').arguments['types'],
          ['steps', 'sleep']);
      await health.load();
      expect(health.kinds, {HealthKind.steps, HealthKind.sleep});
      expect(health.data, isEmpty, reason: 'helsedata lagres ikke');
    });

    test('søvn fra to apper telles én gang, og på dagen man våkner', () {
      Reading night(int h1, int h2) => Reading(DateTime(2026, 5, 1, h1), [7.0],
          end: DateTime(2026, 5, 2, h2));
      final nap = Reading(DateTime(2026, 5, 2, 14), [1.0],
          end: DateTime(2026, 5, 2, 15));
      final list = withoutOverlap([nap, night(23, 6), night(22, 6)]);
      expect(list.length, 2);
      expect(perDay(HealthKind.sleep, list), [(DateTime(2026, 5, 2), 8.0)]);
      expect(
          perDay(HealthKind.weight, [
            Reading(DateTime(2026, 5, 1, 8), [80]),
            Reading(DateTime(2026, 5, 1, 20), [82]),
          ]),
          [(DateTime(2026, 5, 1), 81.0)]);
    });

    test('deler nye økter og mat, og sender bare det som er endret', () async {
      final old = DateTime.now().subtract(const Duration(days: 3));
      store.history.add(
          Workout('Gammel', old, [], end: old.add(const Duration(hours: 1))));
      log(60, 5);
      store.active!.exs.first.sets.last.done = false;
      store.finishWorkout();
      // Emulerer en økt som varte en stund.
      store.history.last.end =
          store.history.last.start.add(const Duration(minutes: 40));
      eat(200);
      await health.choose({}, {HealthShare.workouts, HealthShare.diary});
      await health.push();
      final first = sent('upsert');
      expect(first.map((m) => m['type']), ['exercise', 'food'],
          reason: 'den gamle økta sendes ikke');
      expect(first.first['notes'], 'Benkpress: 60 kg × 5, 60 kg × 5');
      expect((first.last['kcal'], first.last['protein'], first.last['fat']),
          (280.0, 24.0, null));

      calls.clear();
      await health.push();
      expect(sent('upsert'), isEmpty);
      eat(100);
      await health.push();
      expect(sent('upsert').single['kcal'], 420.0);

      calls.clear();
      store.clearHistory();
      await health.push();
      expect(sent('delete').single['type'], 'exercise');

      // Slås delingen av, blir det som er delt, liggende.
      calls.clear();
      await health.choose({}, {});
      store.eaten = [];
      await health.push();
      expect(sent('delete'), isEmpty);
    });

    test('feilet sending prøves igjen, og ulesbare data sletter ingenting',
        () async {
      eat(100);
      writeError = PlatformException(code: 'x');
      await health.choose({}, {HealthShare.diary});
      await health.push();
      expect(health.error, isNotNull);
      writeError = null;
      calls.clear();
      await health.push();
      expect(sent('upsert').length, 1);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('data', 'ødelagt');
      await store.load();
      expect(store.unreadable, isTrue);
      calls.clear();
      await health.push();
      await health.load();
      store.save();
      await store.load();
      await health.push();
      expect(sent('delete'), isEmpty);
    });

    test('vekt fra Garmin deles, men slettes ikke når Garmin kobles fra',
        () async {
      addTearDown(garmin.disconnect);
      final now = DateTime.now();
      garmin.list = [
        Body(now.subtract(const Duration(days: 2)), 81),
        Body(now, 80, fat: 18),
      ];
      await health.choose({}, {HealthShare.scale});
      await health.push();
      expect(sent('upsert').map((m) => (m['type'], m['value'])),
          [('weight', 80.0), ('fat', 18.0)]);
      calls.clear();
      garmin.list = [];
      await health.push();
      expect(sent('delete'), isEmpty);
    });

    testWidgets('velg funksjoner, se tall og åpne grafen', (t) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final day = dayOf(DateTime.now());
      DateTime ago(int n, [int h = 0]) =>
          DateTime(day.year, day.month, day.day - n, h);
      answer = {
        'steps': [
          for (var i = 6; i >= 0; i--)
            {'t': ms(ago(i)), 'v': [i == 0 ? 8432.0 : 6000.0]}
        ],
        'sleep': [
          {'t': ms(ago(1, 23)), 'e': ms(ago(0, 7)), 'v': [7.5, 1.2, 4.3, 2.0, .5]}
        ],
        'exercise': [
          {
            't': ms(ago(1, 17)), 'e': ms(ago(1, 18)), 'v': [60.0],
            'n': 'Løping', 's': 'com.sec.android.app.shealth'
          }
        ],
      };
      deny = {'exercise'};
      await t.pumpWidget(const App());
      await go(t, 'Helse');
      await t.tap(find.text('Velg funksjoner'));
      await t.pumpAndSettle();
      await t.tap(find.text('Skritt'));
      await scrollTo(t, find.text('Trening'));
      await t.tap(find.text('Trening'));
      await scrollTo(t, find.text('Søvn'));
      await t.tap(find.text('Søvn'));
      await t.pumpAndSettle();
      await t.tap(find.text('Lagre'));
      await t.pumpAndSettle();
      expect(find.text('Noe mangler fortsatt tilgang'), findsOneWidget);
      await t.tap(find.text('Avbryt'));
      await t.pumpAndSettle();
      expect(find.text('8${'\u00A0'}432'), findsOneWidget);
      expect(find.text('snitt 6${'\u00A0'}000'), findsOneWidget);
      expect(find.text('7 t 30 min'), findsOneWidget);
      expect(find.text('Mangler tilgang'), findsOneWidget);

      deny = {};
      await t.tap(find.text('Mangler tilgang'));
      await t.pumpAndSettle();
      expect(find.textContaining('Sist: Løping'), findsOneWidget);
      await t.tap(find.textContaining('Sist: Løping'));
      await t.pumpAndSettle();
      await scrollTo(t, find.text('Løping'));
      await t.tap(find.text('Løping'));
      await t.pumpAndSettle();
      expect(find.text('5,2 km'), findsOneWidget);
      await t.tapAt(const Offset(20, 40));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('8${'\u00A0'}432'));
      await t.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await spin(t, 'Periode', i);
        expect(find.text('Dag for dag'), findsWidgets);
      }
      await t.pageBack();
      await t.pumpAndSettle();
      await go(t, 'Hjem');
      await scrollTo(t, find.text('Søvn'));
      expect(find.text('Søvn', skipOffstage: false), findsOneWidget);
    });

    testWidgets('nullstill treningsøktene fra Health', (t) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      Map row(DateTime end) => {
            't': ms(end.subtract(const Duration(minutes: 1))),
            'e': ms(end), 'v': [1.0], 'n': 'Økt',
          };
      final now = DateTime.now();
      final old = [for (var i = 0; i < 34; i++) row(now)];
      answer = {'exercise': old};
      await health.choose({HealthKind.exercise}, {});
      await t.pumpWidget(const App());
      await go(t, 'Helse');
      expect(find.text('34 økter'), findsOneWidget);
      await t.tap(find.text('34 økter'));
      await t.pumpAndSettle();
      await scrollTo(t, find.text('Nullstill øktene'));
      await t.tap(find.text('Nullstill øktene'));
      await t.pumpAndSettle();
      await t.tap(find.text('Nullstill'));
      await t.pumpAndSettle();
      expect(find.text('Ingen økter siden du nullstilte.'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('0 økter'), findsOneWidget);
      expect(find.text('Uten data siste 30 dager'), findsNothing);
      expect(sent('delete'), isEmpty);

      // Nye økter teller, også etter omstart.
      answer = {
        'exercise': [...old, row(DateTime.now().add(const Duration(minutes: 1)))]
      };
      await health.load();
      await health.refresh(force: true);
      await t.pumpAndSettle();
      expect(find.text('1 økt'), findsOneWidget);
      await t.tap(find.text('1 økt'));
      await t.pumpAndSettle();
      await scrollTo(t, find.text('Angre nullstilling'));
      await t.tap(find.text('Angre nullstilling'));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('35 økter'), findsOneWidget);
    });

    testWidgets('alle funksjoner tåler tomme og fulle data', (t) async {
      t.view.physicalSize = const Size(720, 1280);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final now = DateTime.now();
      for (final full in [false, true]) {
        answer = {
          if (full)
            for (final k in HealthKind.values)
              k.name: [
                for (var i = 3; i >= 0; i--)
                  {
                    't': ms(now.subtract(Duration(days: i, hours: 1))),
                    if (k.sum == Sum.session)
                      'e': ms(now.subtract(Duration(days: i))),
                    'v': [120.0 + i, 80.0, 90.0, 70.0, 1.0],
                  }
              ]
        };
        await health.choose(HealthKind.values.toSet(), {});
        for (final k in HealthKind.values) {
          await t.pumpWidget(MaterialApp(
              key: UniqueKey(),
              home: Scaffold(
                  body: Column(children: [
                Row(children: [Expanded(child: HealthTile(k))]),
                Expanded(child: HealthDetailPage(k)),
              ]))));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: k.name);
          expect(find.textContaining('Ingen data'),
              full ? findsNothing : findsWidgets,
              reason: k.name);
        }
      }
    });
  });

  group('Matretter og varer fra butikken', () {
    late FoodTable table;
    late Set<String> official;
    setUpAll(() {
      final mat = File('assets/mat.json').readAsStringSync();
      table = fullTable(mat, File('assets/varer.json').readAsStringSync());
      official = {for (final f in FoodTable.parse(mat).foods) f.name};
    });

    test('varene er hele, rimelige og unike', () {
      final shop = [for (final f in table.foods) if (f.group == shopFoods) f];
      expect(shop.length, greaterThan(300));
      expect({for (final f in shop) f.code}.length, shop.length);
      expect({for (final f in shop) f.name.toLowerCase()}.length, shop.length);
      final files = {
        for (final f in Directory('assets/food').listSync())
          f.path.split('/').last.replaceAll('.webp', '')
      };
      for (final f in shop) {
        expect(f.complete, isTrue, reason: f.name);
        expect(gtinFrom(f.code!), f.code, reason: f.name);
        // Menyen slår opp på navn, så ingen vare får ta et navn derfra.
        expect(official, isNot(contains(f.name)));
        expect(f.kcal, inInclusiveRange(0, maxKcal), reason: f.name);
        expect(f.protein! + f.carbs! + f.fat!, lessThanOrEqualTo(101),
            reason: f.name);
        if (f.pic != null) expect(files, contains(f.pic), reason: f.name);
      }
    });

    test('alle rettene kan søkes opp og føres som en porsjon', () {
      final all = {for (final f in table.foods) if (f.group == dishGroup) f.name: f};
      for (final p in DietPlan.values) {
        for (final d in dishesFor(p)) {
          expect(all.containsKey(d.name) || official.contains(d.name), isTrue,
              reason: d.name);
        }
      }
      expect(all.length, greaterThan(200));
      for (final f in all.values) {
        final (name, grams) = f.portions.single;
        expect(name, 'porsjon');
        expect(f.kcal! * grams / 100, inInclusiveRange(120, 750),
            reason: f.name);
        expect(picFor(f), isNotNull, reason: f.name);
      }
      expect(all['Fårikål med poteter']!.matches('fårikål'), isTrue);
    });

    test('egen utgave av en vare erstatter den i lista', () async {
      final f = table.foods.last;
      expect(f.group, shopFoods);
      store.foods = [Food('Min utgave', myFoods, code: f.code, kcal: 1)];
      final all = withOwn(table.foods);
      expect(all.where((x) => x.code == f.code).single.name, 'Min utgave');
      expect(all.length, table.foods.length);
      store.foods = [];
    });
  });

  group('Middager', () {
    late Map<String, Food> foods;
    setUpAll(() {
      final t = FoodTable.parse(File('assets/mat.json').readAsStringSync());
      foods = {for (final f in t.foods) f.name: f};
    });

    test('alle middager er med én gang, og hvert filter holder grensen', () {
      final all = dinners(foods);
      final names = {
        for (final p in DietPlan.values)
          for (final d in dishesFor(p))
            if (d.slot == Slot.dinner) d.name
      };
      expect(all.length, names.length);
      expect({for (final m in all) m.dish.name}, names);
      for (final n in Nutrition.values) {
        expect(all.where(n.test).length, greaterThanOrEqualTo(8),
            reason: n.label);
      }
      // Næringsinnholdet skal gå opp: 4 kcal per gram protein og karbohydrat,
      // 9 per gram fett og 2 per gram fiber.
      for (final m in all) {
        expect(m.protein * 4 + m.carbs * 4 + m.fat * 9 + m.fiber * 2,
            closeTo(m.kcal, m.kcal * .08), reason: m.dish.name);
        expect(m.sat, lessThanOrEqualTo(m.fat), reason: m.dish.name);
      }
      expect(Nutrition.highCarb.toggle({Nutrition.lowCarb, Nutrition.lowFat}),
          {Nutrition.lowFat, Nutrition.highCarb});
    });

    test('typene stemmer med rettene', () {
      final all = dinners(foods);
      for (final (diet, kind) in [
        (DietPlan.vegan, DinnerKind.vegan),
        (DietPlan.vegetarian, DinnerKind.vegetarian),
      ]) {
        final names = {for (final d in dishesFor(diet)) d.name};
        for (final m in all) {
          expect(kind.test(m), names.contains(m.dish.name),
              reason: '${kind.label}: ${m.dish.name}');
        }
      }
      for (final m in all) {
        expect(DinnerKind.values.skip(1).where((k) => k.test(m)), isNotEmpty,
            reason: m.dish.name);
      }
      bool kind(String name, DinnerKind k) =>
          k.test(all.firstWhere((m) => m.dish.name == name));
      expect(kind('Kyllingboller med spagetti', DinnerKind.poultry), isTrue);
      expect(kind('Fårikål med poteter', DinnerKind.meat), isTrue);
      expect(kind('Kveite med asparges', DinnerKind.fish), isTrue);
    });

    testWidgets('filtrer, åpne, doble og legg i dagboka', (t) async {
      t.view.physicalSize = const Size(360, 5000);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.runAsync(loadFoods);
      await t.pumpWidget(const App());
      await go(t, 'Mat', 'Middager');
      final all = dinners(foods);
      expect(find.text('${all.length} middager'), findsOneWidget);
      await t.tap(find.text('Lavkarbo'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kalorifattig'));
      await t.pumpAndSettle();
      final hits = [
        for (final m in all)
          if (m.carbs <= 20 && m.kcal <= 450) m
      ];
      expect(find.text('${hits.length} middager'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'finnes ikke');
      await t.pumpAndSettle();
      expect(find.text('0 middager'), findsOneWidget);
      await t.tap(find.text('Nullstill filtrene'));
      await t.pumpAndSettle();
      expect(find.text('${all.length} middager'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'fårikål');
      await t.pumpAndSettle();
      await t.tap(find.text('Fårikål med poteter'));
      await t.pumpAndSettle();
      expect(find.text('Av dette mettet fett'), findsOneWidget);
      expect(find.text('380 g fårikål'), findsOneWidget);
      await spin(t, 'Mengde', 3); // halv, 1, 1,5, 2
      expect(find.text('760 g fårikål'), findsOneWidget);
      await t.tap(find.text('Bruk i ukemenyen i dag'));
      await t.pumpAndSettle();
      expect(dishFor(today(), Slot.dinner).name, 'Fårikål med poteter');
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.tap(find.text('Legg i dagboka'));
      await t.pumpAndSettle();
      expect([for (final e in store.eaten) e.grams], [760, 400]);
      expect(find.byType(DinnerPage), findsNothing);
    });
  });

  group('Bilder av mat', () {
    test('hver matvare og rett peker på et bilde med kreditering', () {
      final files = {
        for (final f in Directory('assets/food').listSync())
          f.path.split('/').last.replaceAll('.webp', '')
      };
      final names = {
        for (final f
            in FoodTable.parse(File('assets/mat.json').readAsStringSync())
                .foods)
          f.name
      };
      final used = <String>{...foodPics.keys, ...dishPics.values};
      expect(used, files);
      expect(picCredits.keys.toSet(), files);
      final sources = File('assets/KILDER.md').readAsStringSync();
      for (final f in files) {
        expect(sources, contains('`$f.webp`'));
      }
      final listed = [for (final v in foodPics.values) ...v.split('|')];
      expect(listed.toSet().length, listed.length);
      expect(listed.where((n) => !names.contains(n)), isEmpty);
      expect(listed.length, greaterThan(1700));
    });

    test('alle retter i alle dietter får bilde', () {
      final all = {
        for (final p in DietPlan.values)
          for (final d in dishesFor(p)) d.name: d
      };
      for (final name in dishPics.keys) {
        expect(all.keys.any((n) => n == name || n.startsWith('$name og ')),
            isTrue,
            reason: name);
      }
      for (final d in all.values) {
        expect(dishPicOf(d) != null || dishParts(d).isNotEmpty, isTrue,
            reason: d.name);
      }
    });

    test('skannet vare får bare bilde fra Open Food Facts', () {
      Food at(Object? url) => parseProduct('1',
          {'product': {'product_name': 'A', 'image_front_small_url': url}})!;
      const ok = 'https://images.openfoodfacts.org/images/a.200.jpg';
      expect(at(ok).image, ok);
      expect(Food.fromJson(jsonDecode(jsonEncode(at(ok)))).image, ok);
      expect(at('http://images.openfoodfacts.org/a.jpg').image, isNull);
      expect(at('https://example.com/a.jpg').image, isNull);
      expect(at(3).image, isNull);
    });
  });
}
