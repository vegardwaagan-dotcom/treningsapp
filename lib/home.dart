import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'diary.dart';
import 'fasting.dart';
import 'food.dart';
import 'garmin.dart';
import 'glass.dart';
import 'health.dart';
import 'health_page.dart';
import 'interval_page.dart';
import 'report.dart';
import 'plan.dart';
import 'program.dart';
import 'settings.dart';
import 'trip_page.dart';
import 'ui.dart';
import 'update.dart';
import 'workout.dart';

/// Starter en økt, og spør først hvis en annen er i gang.
Future<void> _start(BuildContext context, VoidCallback start) async {
  if (store.active != null) {
    final ok = await confirm(
        context,
        'Du har en økt i gang',
        '«${store.active!.name}» er ikke fullført. Vil du forkaste den og starte en ny?',
        'Forkast og start ny',
        destructive: true);
    if (!ok || !context.mounted) return;
    store.discardWorkout();
  }
  start();
  if (context.mounted) openWorkout(context);
}

/// Fra widgeten: fortsetter økta som er i gang, eller starter neste i
/// programmet. Uten program blir man på forsiden.
void openNext(BuildContext context) {
  final p = store.plan;
  if (store.active == null && p != null && !p.finished) {
    store.startPlanWorkout();
  }
  if (store.active != null) openWorkout(context);
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard();
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final active = store.active;
    if (active == null) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tile(
        color: accent,
        child: ListTile(
          onTap: () => openWorkout(context),
          textColor: onAccent,
          iconColor: onAccent,
          title: Text(active.name,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Økt i gang. Trykk for å fortsette.'),
          trailing: const Icon(Icons.arrow_forward),
        ),
      ),
    );
  }
}

/// Oversikt over dagen. Hvert kort åpner delen det hører til.
class HomePage extends StatefulWidget {
  final void Function(int tab, [int? part]) go;
  const HomePage({super.key, required this.go});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Timer tick;

  @override
  void initState() {
    super.initState();
    // Fasten går videre mens siden står åpen.
    tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      garmin.refresh();
      health.refresh();
    });
  }

  @override
  void dispose() {
    tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final now = DateTime.now();
    final eaten = store.eaten.where((e) => e.day == today());
    final kcal = sumOf(eaten, (f) => f.kcal).$1;
    final protein = sumOf(eaten, Nutrient.protein.of).$1;
    final f = store.fasting, start = f.start;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset(context)),
      children: [
        PageTitle('I dag',
            over: cap(dayFmt(now)),
            trailing: GlassButton(
                icon: CupertinoIcons.gear_alt,
                tooltip: 'Innstillinger',
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SettingsPage())))),
        const UpdateCard(),
        const _ActiveCard(),
        const TripCard(),
        const IntervalCard(),
        _Week(onPick: () => widget.go(1, 0)),
        const SizedBox(height: 16),
        const TripStartCard(),
        // På søndager er rapporten det første man ser etter ukesmålet.
        if (now.weekday == DateTime.sunday) ...[
          const SizedBox(height: 16),
          const _ReportCard(),
        ],
        const SizedBox(height: 16),
        _pair(
          StatTile(
              icon: Icons.restaurant,
              color: Area.food,
              label: 'Mat',
              value: '${thousands(kcal)} kcal',
              detail: store.needs == null
                  ? '${formatNum(protein, 'g')} protein'
                  : 'av ${thousands(store.needs!.kcal.toDouble())} kcal',
              progress:
                  store.needs == null ? null : kcal / store.needs!.kcal,
              onTap: () => widget.go(2, 0)),
          StatTile(
              icon: CupertinoIcons.drop_fill,
              color: Area.drink,
              label: 'Drikke',
              value: liters(f.waterToday),
              detail: 'av ${liters(f.goal)}',
              progress: f.waterToday / f.goal,
              onTap: () => widget.go(2, 3)),
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: garmin,
          builder: (_, _) => _pair(
            StatTile(
                icon: Icons.hourglass_bottom,
                color: Area.fasting,
                label: 'Faste',
                value: start == null
                    ? 'Av'
                    : f.end!.isAfter(now)
                        ? '${now.difference(start).inHours} t ${now.difference(start).inMinutes % 60} min'
                        : 'Ferdig',
                detail: start == null
                    ? 'Trykk for å starte'
                    : 'av ${lengthFmt(f.hours)}',
                progress: start == null
                    ? null
                    : now.difference(start).inMinutes / (f.hours * 60),
                onTap: () => widget.go(2, 3)),
            _weight(now),
          ),
        ),
        ListenableBuilder(
          listenable: health,
          builder: (_, _) {
            // De to viktigste av funksjonene som er valgt.
            final top = {
              for (final k in const [
                HealthKind.steps,
                HealthKind.sleep,
                HealthKind.heart
              ])
                if (health.kinds.contains(k)) k,
              ...health.kinds,
            }.take(2).toList();
            if (top.isEmpty || !health.available) return const SizedBox();
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _pair(HealthTile(top.first),
                  top.length > 1 ? HealthTile(top.last) : const SizedBox()),
            );
          },
        ),
        if (now.weekday != DateTime.sunday) ...[
          const SizedBox(height: 16),
          const _ReportCard(),
        ],
      ],
    );
  }

  Widget _weight(DateTime now) {
    final last = garmin.list.lastOrNull;
    final from = DateTime(now.year, now.month, now.day - 30);
    final first =
        garmin.list.where((b) => !b.time.isBefore(from)).firstOrNull;
    final diff = first == null ? 0.0 : last!.weight - first.weight;
    return StatTile(
        icon: Icons.monitor_weight_outlined,
        color: Area.weight,
        label: 'Vekt',
        value: last == null ? '–' : '${num1(last.weight)} kg',
        detail: !garmin.connected
            ? 'Koble til vekten'
            : last == null
                ? 'Ingen målinger'
                : first == null
                    ? shortDate(last.time)
                    : diff.abs() < .05
                        ? 'Uendret på 30 dager'
                        : '${diff > 0 ? '+' : '−'}${num1(diff.abs())} kg på 30 dager',
        onTap: () => widget.go(3, 1));
  }

  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: a),
          const SizedBox(width: 14),
          Expanded(child: b),
        ]),
      );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard();
  @override
  Widget build(BuildContext context) => Tile(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: const IconTile(CupertinoIcons.chart_bar_fill, Area.other),
          title: const Text('Ukesrapport',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          subtitle: Text('Uke ${weekNumber(reportWeek(DateTime.now()))}',
              style: mutedText),
          trailing:
              Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
          onTap: () => openReport(context),
        ),
      );
}

/// Programmet man følger, og egne programmer.
class ProgramsPage extends StatelessWidget {
  const ProgramsPage({super.key});

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset(context)),
      children: [
        const _ActiveCard(),
        const TripCard(),
        const IntervalCard(),
        PlanCard(onStart: (_) => _start(context, store.startPlanWorkout)),
        const Heading('Kondisjon'),
        const TripStartCard(),
        const SizedBox(height: 14),
        Tile(
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: const IconTile(CupertinoIcons.timer, Area.training),
            title: const Text('Intervaller',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            subtitle: Text('Klokke med lyd for 4 × 4, 45/15 og Tabata',
                style: mutedText),
            trailing:
                Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
            onTap: () => openIntervals(context),
          ),
        ),
        Heading('Programmer',
            trailing: TextButton.icon(
              onPressed: () => editProgram(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Nytt'),
            )),
        for (final p in store.programs)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Tile(
              child: InkWell(
                onTap: () => editProgram(context, p),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text(
                              p.items
                                  .map((i) => store.ex(i.exId).name)
                                  .join(', '),
                              style: mutedText),
                          const SizedBox(height: 14),
                          Row(children: [
                    IconButton(
                        tooltip: 'Rediger ${p.name}',
                        icon: Icon(CupertinoIcons.pencil, color: muted),
                        onPressed: () => editProgram(context, p)),
                    const SizedBox(width: 8),
                    Expanded(child: FilledButton.tonal(
                        onPressed: () => _start(
                            context, () => store.startWorkout(p.name, p.items)),
                        child: const Text('Start'))),
                          ]),
                        ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => _start(context, () => store.startWorkout('Fri økt', [])),
          child: const Text('Start en tom økt'),
        ),
      ],
    );
  }
}

/// Ukesmålet, og veien videre til neste økt.
class _Week extends StatelessWidget {
  final VoidCallback onPick;
  const _Week({required this.onPick});

  Future<void> _reset(BuildContext context) async {
    if (await confirm(
        context,
        'Nullstille uka?',
        'Telleren går tilbake til 0 økter denne uka. Øktene blir liggende i historikken.',
        'Nullstill',
        destructive: true)) {
      store.resetWeek();
    }
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final now = DateTime.now();
    final monday = weekStart(now);
    final week = store.counted(monday);
    final hidden = store.inWeek(monday).length > week.length;
    final days = {for (final w in week) w.start.weekday};
    final streak = store.streak;
    return Tile(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Ring(
              value: week.length / store.weeklyGoal,
              color: week.length >= store.weeklyGoal ? good : accent,
              child: ExcludeSemantics(
                child: week.length >= store.weeklyGoal
                    ? Icon(Icons.check_rounded, size: 40, color: good)
                    : Text('${week.length}',
                        style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            fontFeatures: tabular)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${week.length} av ${store.weeklyGoal} økter denne uka',
                    style: titleText),
                const SizedBox(height: 4),
                Text(
                    streak > 0
                        ? 'Ukesmålet nådd $streak ${streak == 1 ? 'uke' : 'uker'} på rad'
                        : 'Nå ukesmålet for å starte en rekke',
                    style: mutedText),
              ]),
            ),
            if (week.isNotEmpty || hidden)
              MenuButton(tooltip: 'Valg for uka', items: [
                if (week.isNotEmpty)
                  MenuChoice(
                      'Nullstill uka',
                      CupertinoIcons.arrow_counterclockwise,
                      () => _reset(context),
                      destructive: true),
                if (hidden)
                  MenuChoice('Angre nullstilling', CupertinoIcons.arrow_uturn_left,
                      () => store.resetWeek(undo: true)),
              ]),
          ]),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var d = 1; d <= 7; d++)
                Column(children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: days.contains(d) ? accent : surface2,
                      boxShadow: days.contains(d)
                          ? [
                              BoxShadow(
                                  color: accent.withValues(alpha: .4),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3))
                            ]
                          : null,
                      border: d == now.weekday
                          ? Border.all(color: ink, width: 2)
                          : null,
                    ),
                    child: days.contains(d)
                        ? Icon(Icons.check, size: 20, color: onAccent)
                        : null,
                  ),
                  const SizedBox(height: 6),
                  Text(const ['ma', 'ti', 'on', 'to', 'fr', 'lø', 'sø'][d - 1],
                      style: TextStyle(
                          fontSize: 15,
                          color: d == now.weekday ? ink : muted)),
                ]),
            ],
          ),
          if (store.active == null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: switch (store.plan) {
                final p? when !p.finished => FilledButton(
                    onPressed: () => _start(context, store.startPlanWorkout),
                    child: Text('Start ${p.next.name}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                _ => FilledButton(
                    onPressed: onPick, child: const Text('Velg en økt')),
              },
            ),
          ],
        ]),
      ),
    );
  }
}
