import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'plan.dart';
import 'program.dart';
import 'ui.dart';
import 'update.dart';
import 'workout.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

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

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final active = store.active;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(children: [
          Expanded(
              child: Text(cap(dayFmt(DateTime.now())),
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w700))),
          PopupMenuButton<String>(
            tooltip: 'Meny',
            onSelected: (v) => switch (v) {
              'goal' => _goal(context),
              'export' => _export(context),
              'update' => checkFromMenu(context),
              _ => _import(context),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'goal', child: Text('Endre ukesmål')),
              PopupMenuItem(
                  value: 'export', child: Text('Kopier sikkerhetskopi')),
              PopupMenuItem(
                  value: 'import', child: Text('Hent inn sikkerhetskopi')),
              PopupMenuItem(
                  value: 'update', child: Text('Se etter oppdatering')),
            ],
          ),
        ]),
        const SizedBox(height: 8),
        const UpdateCard(),
        const _Week(),
        if (active != null) ...[
          const SizedBox(height: 12),
          Card(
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
        ],
        const SizedBox(height: 12),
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
                    const SizedBox(width: 12),
                    FilledButton(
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

  void _goal(BuildContext context) => showDialog(
        context: context,
        builder: (_) => SimpleDialog(
          title: const Text('Økter per uke'),
          children: [
            for (var n = 1; n <= 7; n++)
              ListTile(
                title: Text(n == 1 ? '1 økt' : '$n økter'),
                trailing: n == store.weeklyGoal
                    ? const Icon(Icons.check, color: accent)
                    : null,
                onTap: () {
                  store.weeklyGoal = n;
                  store.save();
                  Navigator.pop(context);
                },
              ),
          ],
        ),
      );

  Future<void> _export(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: store.export()));
    if (context.mounted) {
      toast(context, 'Kopiert. Lim den inn i et notat eller en e-post.');
    }
  }

  Future<void> _import(BuildContext context) async {
    final raw = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!context.mounted) return;
    if (raw == null || !raw.trimLeft().startsWith('{')) {
      return toast(context,
          'Fant ingen sikkerhetskopi. Kopier teksten først, og prøv igjen.');
    }
    if (await confirm(
        context,
        'Erstatte alt i appen?',
        'Programmer og historikk byttes ut med sikkerhetskopien på utklippstavlen.',
        'Erstatt',
        destructive: true)) {
      final ok = store.import(raw);
      if (context.mounted) {
        toast(
            context,
            ok
                ? 'Sikkerhetskopien er hentet inn.'
                : 'Teksten er ikke en gyldig sikkerhetskopi. Ingenting er endret.');
      }
    }
  }
}

class _Week extends StatelessWidget {
  const _Week();
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final now = DateTime.now();
    final monday = weekStart(now);
    final week = store.inWeek(monday);
    final days = {for (final w in week) w.start.weekday};
    final streak = store.streak;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${week.length} av ${store.weeklyGoal} økter denne uka',
              style: titleText),
          const SizedBox(height: 4),
          Text(
              streak > 0
                  ? 'Ukesmålet nådd $streak ${streak == 1 ? 'uke' : 'uker'} på rad'
                  : 'Nå ukesmålet for å starte en rekke',
              style: mutedText),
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
                        ? const Icon(Icons.check, size: 20, color: onAccent)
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
        ]),
      ),
    );
  }
}
