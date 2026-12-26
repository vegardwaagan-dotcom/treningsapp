import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'diary.dart';
import 'fasting.dart';
import 'food.dart';
import 'garmin.dart';
import 'glass.dart';
import 'plan.dart';
import 'program.dart';
import 'settings.dart';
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

class _ActiveCard extends StatelessWidget {
  const _ActiveCard();
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final active = store.active;
    if (active == null) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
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
    WidgetsBinding.instance.addPostFrameCallback((_) => garmin.refresh());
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
        _Week(onPick: () => widget.go(1, 0)),
        const SizedBox(height: 12),
        _pair(
          _Tile(
              icon: Icons.restaurant,
              color: Area.food,
              label: 'Mat',
              value: '${thousands(kcal)} kcal',
              detail: '${formatNum(protein, 'g')} protein',
              onTap: () => widget.go(2, 0)),
          _Tile(
              icon: CupertinoIcons.drop_fill,
              color: Area.drink,
              label: 'Drikke',
              value: liters(f.waterToday),
              detail: 'av ${liters(f.goal)}',
              progress: f.waterToday / f.goal,
              onTap: () => widget.go(2, 2)),
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: garmin,
          builder: (_, _) => _pair(
            _Tile(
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
                onTap: () => widget.go(2, 2)),
            _weight(now),
          ),
        ),
      ],
    );
  }

  Widget _weight(DateTime now) {
    final last = garmin.list.lastOrNull;
    final from = DateTime(now.year, now.month, now.day - 30);
    final first =
        garmin.list.where((b) => !b.time.isBefore(from)).firstOrNull;
    final diff = first == null ? 0.0 : last!.weight - first.weight;
    return _Tile(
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
        onTap: () => widget.go(3));
  }

  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: b),
        ]),
      );
}

/// Ett tall fra en del av appen.
class _Tile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label, value, detail;
  final double? progress;
  final VoidCallback onTap;
  const _Tile(
      {required this.icon,
      required this.color,
      required this.label,
      required this.value,
      required this.detail,
      this.progress,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Card(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconTile(icon, color),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(label,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600))),
                  Icon(CupertinoIcons.chevron_forward, size: 14, color: muted),
                ]),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.5,
                          fontFeatures: tabular)),
                ),
                const SizedBox(height: 2),
                Text(detail, style: TextStyle(color: muted, fontSize: 13)),
                if (progress case final p?) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                      value: p.clamp(0, 1),
                      color: color,
                      backgroundColor: surface2,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3)),
                ],
              ]),
            ),
          ),
        ),
      );
}

/// 8-ukersprogrammet og egne programmer.
class ProgramsPage extends StatelessWidget {
  const ProgramsPage({super.key});

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset(context)),
      children: [
        const _ActiveCard(),
        PlanCard(onStart: (_) => _start(context, store.startPlanWorkout)),
        Heading('Programmer',
            trailing: TextButton.icon(
              onPressed: () => editProgram(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Nytt'),
            )),
        for (final p in store.programs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: InkWell(
                onTap: () => editProgram(context, p),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                              p.items
                                  .map((i) => store.ex(i.exId).name)
                                  .join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: mutedText),
                        ],
                      ),
                    ),
                    IconButton(
                        tooltip: 'Rediger ${p.name}',
                        icon: Icon(CupertinoIcons.pencil, color: muted),
                        onPressed: () => editProgram(context, p)),
                    const SizedBox(width: 4),
                    FilledButton.tonal(
                        onPressed: () => _start(
                            context, () => store.startWorkout(p.name, p.items)),
                        child: const Text('Start')),
                  ]),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                          fontSize: 13,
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
