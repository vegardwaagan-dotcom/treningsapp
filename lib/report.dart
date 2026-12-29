import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoSwitch;
import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'diary.dart';
import 'fasting.dart';
import 'food.dart';
import 'garmin.dart';
import 'health.dart';
import 'ui.dart';

/// Ukesnummeret etter ISO 8601, som i norske kalendere.
int weekNumber(DateTime d) {
  final t = DateTime.utc(d.year, d.month, d.day + 4 - d.weekday);
  return t.difference(DateTime.utc(t.year)).inDays ~/ 7 + 1;
}

DateTime addWeeks(DateTime monday, int n) =>
    DateTime(monday.year, monday.month, monday.day + 7 * n);

/// Tallene for én uke. Det som ikke er målt, er null.
class WeekFacts {
  final int sessions, minutes, sets, rounds;
  final double kg;
  final double? weight, sleep, steps, kcal, protein;
  final int weighings, nights, stepDays, foodDays;

  WeekFacts._(
      this.sessions, this.minutes, this.sets, this.rounds, this.kg,
      this.weight, this.weighings, this.sleep, this.nights, this.steps,
      this.stepDays, this.kcal, this.protein, this.foodDays);

  factory WeekFacts(DateTime monday, Map<HealthKind, List<Reading>> data) {
    final end = addWeeks(monday, 1);
    bool inside(DateTime t) => !t.isBefore(monday) && t.isBefore(end);
    double? mean(List<double> v) =>
        v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    List<double> days(HealthKind k) => [
          for (final (d, v) in perDay(k, data[k] ?? const []))
            if (inside(d)) v
        ];
    final ws = store.counted(monday);
    // Garmin-vekten sender også til Health, så bare én av dem brukes.
    final scale = [
      for (final b in garmin.list)
        if (inside(b.time)) b.weight
    ];
    final weights = scale.isEmpty ? days(HealthKind.weight) : scale;
    final sleep = days(HealthKind.sleep), steps = days(HealthKind.steps);
    final eaten = store.eaten.where((e) => inside(e.day)).toList();
    final food = {for (final e in eaten) e.day}.length;
    double? perFoodDay(num? Function(Food) of) =>
        food == 0 ? null : sumOf(eaten, of).$1 / food;
    return WeekFacts._(
        ws.length,
        ws.fold(0, (a, w) => a + w.duration.inMinutes),
        ws.fold(0, (a, w) => a + w.doneSets.length),
        ws.fold(0, (a, w) => a + (w.intervals?.$1 ?? 0)),
        ws.fold(0, (a, w) => a + w.volume),
        mean(weights),
        weights.length,
        mean(sleep),
        sleep.length,
        mean(steps),
        steps.length,
        perFoodDay((f) => f.kcal),
        perFoodDay(Nutrient.protein.of),
        food);
  }
}

/// Varsel om rapporten de neste fire søndagene.
List<Reminder> reportReminders(DateTime now) => [
      for (var d = 0; d < 28; d++)
        if (DateTime(now.year, now.month, now.day + d, 18) case final at
            when at.weekday == DateTime.sunday && at.isAfter(now))
          Reminder(at, 20, 'Ukesrapporten er klar',
              'Se hvordan uka gikk med trening, vekt, søvn og mat.',
              channel: 'Ukesrapport', open: 'rapport')
    ];

void openReport(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(
        settings: const RouteSettings(name: 'rapport'),
        builder: (_) => const ReportPage()));

/// Uka rapporten åpnes på: denne på søndager, ellers den forrige.
DateTime reportWeek(DateTime now) =>
    addWeeks(weekStart(now), now.weekday == DateTime.sunday ? 0 : -1);

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late DateTime monday = reportWeek(DateTime.now());

  /// Data fra Health for uker som er eldre enn det [health] har i minnet.
  Map<HealthKind, List<Reading>> older = {};
  DateTime? _from;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      health.refresh();
      garmin.refresh();
    });
  }

  Future<void> _go(int weeks) async {
    setState(() => monday = addWeeks(monday, weeks));
    final from = addWeeks(monday, -1);
    final days = DateTime.now().difference(from).inDays + 1;
    if (days <= 30 || _from != null && !from.isBefore(_from!)) return;
    final kinds = [
      for (final k in const [
        HealthKind.sleep,
        HealthKind.steps,
        HealthKind.weight
      ])
        if (health.canRead.contains(k) && health.kinds.contains(k)) k
    ];
    if (kinds.isEmpty || !health.available) return;
    try {
      // Litt ekstra, så de neste ukene bakover alt er hentet.
      final r = await health.read(kinds, days + 28);
      if (r == null || !mounted) return;
      setState(() {
        older = r.$1;
        _from = DateTime.now().subtract(Duration(days: days + 27));
      });
    } on PlatformException catch (e) {
      debugPrint('Ukesrapport: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ukesrapport')),
        body: ListenableBuilder(
          listenable: Listenable.merge([store, health, garmin]),
          builder: (context, _) {
            final data = {...health.data, ...older};
            final now = weekStart(DateTime.now());
            final w = WeekFacts(monday, data);
            final p = WeekFacts(addWeeks(monday, -1), data);
            final sunday = DateTime(monday.year, monday.month, monday.day + 6);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Row(children: [
                  IconButton.filledTonal(
                      tooltip: 'Uka før',
                      iconSize: 28,
                      onPressed: () => _go(-1),
                      icon: const Icon(CupertinoIcons.chevron_back)),
                  Expanded(
                    child: Column(children: [
                      Text('Uke ${weekNumber(monday)}',
                          style: const TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w800)),
                      Text('${shortDate(monday)} – ${shortDate(sunday)}',
                          textAlign: TextAlign.center, style: mutedText),
                    ]),
                  ),
                  IconButton.filledTonal(
                      tooltip: 'Neste uke',
                      iconSize: 28,
                      onPressed: monday.isBefore(now) ? () => _go(1) : null,
                      icon: const Icon(CupertinoIcons.chevron_forward)),
                ]),
                const SizedBox(height: 16),
                ..._cards(w, p),
                const SizedBox(height: 10),
                Tile(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                    child: MergeSemantics(
                      child: Row(children: [
                        const Expanded(
                            child: Text('Varsle meg søndager kl. 18',
                                style: TextStyle(fontSize: 17))),
                        const SizedBox(width: 12),
                        CupertinoSwitch(
                            value: store.reportReminder,
                            activeTrackColor: good,
                            onChanged: (v) {
                              if (v) native('askNotifications');
                              store.setReportReminder(v);
                            }),
                      ]),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );

  List<Widget> _cards(WeekFacts w, WeekFacts p) {
    final goal = store.weeklyGoal;
    final weight = w.weight != null ||
        garmin.connected ||
        health.kinds.contains(HealthKind.weight);
    String diff(double? a, double? b, String Function(double) fmt,
        [double least = 0]) {
      if (a == null || b == null) return '';
      final d = a - b;
      return d.abs() <= least
          ? 'Som uka før'
          : '${d > 0 ? '+' : '−'}${fmt(d.abs())} fra uka før';
    }

    return [
      _Fact(
          Icons.fitness_center,
          Area.training,
          'Trening',
          '${w.sessions} av $goal økter',
          [
            if (w.sessions > 0)
              [
                minutesFmt(w.minutes.toDouble()),
                if (w.sets > 0) '${w.sets} sett',
                if (w.rounds > 0) '${w.rounds} intervalldrag',
              ].join(', '),
            if (w.kg > 0) '${thousands(w.kg)} kg løftet',
            if (p.sessions > 0 || w.sessions > 0)
              w.sessions == p.sessions
                  ? 'Like mange økter som uka før'
                  : diff(w.sessions.toDouble(), p.sessions.toDouble(),
                      (d) => d == 1 ? '1 økt' : '${d.round()} økter'),
          ],
          good: w.sessions >= goal ? 'Ukesmålet er nådd' : null),
      if (weight)
        _Fact(
            Icons.monitor_weight_outlined,
            Area.weight,
            'Vekt',
            w.weight == null ? 'Ikke målt' : '${num1(_tenth(w.weight!))} kg',
            [
              if (w.weighings > 1) 'Snitt av ${w.weighings} målinger',
              diff(w.weight, p.weight, (d) => '${num1(_tenth(d))} kg', .05),
            ]),
      if (w.sleep != null || health.kinds.contains(HealthKind.sleep))
        _Fact(
            Icons.bedtime,
            Area.fasting,
            'Søvn',
            w.sleep == null ? 'Ikke målt' : hoursFmt(w.sleep!),
            [
              if (w.nights > 0)
                w.nights == 1 ? 'Målt én natt' : 'Snitt av ${w.nights} netter',
              diff(w.sleep, p.sleep, hoursFmt, 1 / 60),
            ]),
      if (w.kcal != null || store.eaten.isNotEmpty)
        _Fact(
            Icons.restaurant,
            Area.food,
            'Mat',
            w.kcal == null ? 'Ikke ført' : '${thousands(w.kcal!)} kcal',
            [
              if (w.foodDays > 0)
                w.foodDays == 1
                    ? 'Ført én dag'
                    : 'Snitt av ${w.foodDays} dager',
              if (w.protein != null) '${thousands(w.protein!)} g protein per dag',
              diff(w.kcal, p.kcal, (d) => '${thousands(d)} kcal', .5),
            ]),
      if (w.steps != null || health.kinds.contains(HealthKind.steps))
        _Fact(
            Icons.directions_walk,
            Area.drink,
            'Skritt',
            w.steps == null ? 'Ikke målt' : thousands(w.steps!),
            [
              if (w.stepDays > 0)
                w.stepDays == 1 ? 'Målt én dag' : 'Snitt av ${w.stepDays} dager',
              diff(w.steps, p.steps, thousands, .5),
            ]),
    ];
  }

  static double _tenth(double v) => (v * 10).round() / 10;
}

/// Ett tema i rapporten: navn, stort tall og korte linjer under.
class _Fact extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label, value;
  final String? good;
  final List<String> lines;
  const _Fact(this.icon, this.color, this.label, this.value, this.lines,
      {this.good});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Tile(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: MergeSemantics(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      IconTile(icon, color),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(label,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w600))),
                    ]),
                    const SizedBox(height: 10),
                    Text(value,
                        style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            fontFeatures: tabular)),
                    if (good case final g?)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(g,
                            style: TextStyle(
                                color: palette.good,
                                fontSize: 17,
                                fontWeight: FontWeight.w600)),
                      ),
                    for (final l in lines)
                      if (l.isNotEmpty)
                        Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(l,
                                style: mutedText.copyWith(
                                    fontSize: 17, fontFeatures: tabular))),
                  ]),
            ),
          ),
        ),
      );
}
