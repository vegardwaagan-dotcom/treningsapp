import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'data.dart';
import 'exercise_info.dart';
import 'program.dart';
import 'ui.dart';

void openPlanSetup(BuildContext context) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => const PlanSetupPage()));

void openTest(BuildContext context) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => const TestPage()));

/// Kortet på hjemskjermen.
class PlanCard extends StatelessWidget {
  final void Function(Plan) onStart;
  const PlanCard({super.key, required this.onStart});

  Future<void> _end(BuildContext context) async {
    if (await confirm(context, 'Avslutte 8-ukersprogrammet?',
        'Øktene blir liggende i historikken, men planen og testen slettes.',
        'Avslutt',
        destructive: true)) {
      store.plan = null;
      store.save();
    }
  }

  Future<void> _reset(BuildContext context) async {
    final running = store.active?.plan ?? false;
    if (await confirm(
        context,
        'Starte programmet på nytt?',
        'Du går tilbake til uke 1 og tar en ny starttest. Vektene i programmet slettes. '
            '${running ? 'Økta du har i gang, forkastes. ' : ''}'
            'Fullførte økter blir liggende i historikken.',
        'Nullstill',
        destructive: true)) {
      store.resetPlan();
      if (context.mounted) openTest(context);
    }
  }

  Future<void> _edit(BuildContext context, Plan p) async {
    final picked = await pickWheel(context, 'Hvilken dag vil du endre?',
        {for (final d in p.days) d: d.name}, p.days.first);
    final day = picked?.first;
    if (day != null && context.mounted) {
      editProgram(context, day, inPlan: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final p = store.plan;
    if (p == null || p.finished) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p == null ? '8-ukersprogram' : '8 uker fullført!',
                style: titleText),
            const SizedBox(height: 4),
            Text(
                p == null
                    ? 'Ta en starttest på 10 reps. Appen regner ut vekten du skal bruke på 3 × 12.'
                    : 'Du har gjort alle ${p.total} øktene. Ta en ny starttest for å se hvor mye sterkere du er blitt.',
                style: mutedText),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => openPlanSetup(context),
                child: Text(p == null ? 'Sett opp' : 'Start 8 nye uker')),
          ]),
        ),
      );
    }
    final missing = p.weightExercises.where((e) => p.tests[e.id] == null).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text('Uke ${p.week} av ${Plan.weeks}', style: titleText)),
            MenuButton(tooltip: 'Valg for 8-ukersprogrammet', items: [
              MenuChoice('Rediger øvelsene', CupertinoIcons.pencil,
                  () => _edit(context, p)),
              MenuChoice('Åpne starttesten', CupertinoIcons.timer,
                  () => openTest(context)),
              MenuChoice('Avslutt programmet', CupertinoIcons.xmark_circle,
                  () => _end(context),
                  destructive: true),
            ]),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                  'Økt ${p.done % p.perWeek + 1} av ${p.perWeek} denne programuka: ${p.next.name}',
                  style: mutedText),
              const SizedBox(height: 8),
              for (final i in p.next.items)
                if (p.target(i.exId) case (final kg, final extra)?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Expanded(child: Text(store.ex(i.exId).name)),
                      const SizedBox(width: 8),
                      Text('${kgFmt(kg)} kg × ${i.reps + extra}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: tabular)),
                    ]),
                  ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                  value: p.done / p.total,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  backgroundColor: surface2),
              const SizedBox(height: 14),
              if (missing > 0) ...[
                Text(
                    missing == 1
                        ? '1 øvelse mangler starttest.'
                        : '$missing øvelser mangler starttest.',
                    style: mutedText),
                const SizedBox(height: 8),
                OutlinedButton(
                    style:
                        OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () => openTest(context),
                    child: const Text('Ta starttesten')),
                const SizedBox(height: 8),
              ],
              FilledButton(
                  onPressed: () => onStart(p),
                  child: const Text('Start neste økt')),
              const SizedBox(height: 4),
              TextButton.icon(
                  onPressed: () => _reset(context),
                  icon: const Icon(CupertinoIcons.arrow_counterclockwise,
                      size: 18),
                  label: const Text('Nullstill programmet')),
            ]),
          ),
        ]),
      ),
    );
  }
}

class PlanSetupPage extends StatefulWidget {
  const PlanSetupPage({super.key});
  @override
  State<PlanSetupPage> createState() => _PlanSetupPageState();
}

class _PlanSetupPageState extends State<PlanSetupPage> {
  late final chosen = () {
    final full = {for (final p in fullBodyPrograms()) p.id};
    final have = {
      for (final p in store.programs)
        if (full.contains(p.id)) p.id
    };
    return have.isNotEmpty
        ? have
        : {for (final p in store.programs.take(2)) p.id};
  }();
  int perWeek = 3;

  void _create() {
    store.createPlan(
        store.programs.where((p) => chosen.contains(p.id)).toList(), perWeek);
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const TestPage()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('8-ukersprogram')),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
              onPressed: chosen.isEmpty ? null : _create,
              child: const Text('Videre til starttesten')),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const Heading('Økter per uke'),
            WheelField(
                label: 'Antall',
                options: {for (var n = 2; n <= 5; n++) n: '$n økter'},
                value: perWeek,
                onChanged: (v) => setState(() => perWeek = v)),
            const SizedBox(height: 8),
            Text('${perWeek * Plan.weeks} økter til sammen. Ukesmålet ditt settes til $perWeek.',
                style: mutedText),
            const Heading('Programmer du veksler mellom'),
            for (final p in store.programs)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: chosen.contains(p.id),
                title: Text(p.name),
                subtitle: Text(
                    p.items.map((i) => store.ex(i.exId).name).join(', '),
                    style: mutedText),
                onChanged: (v) => setState(
                    () => v! ? chosen.add(p.id) : chosen.remove(p.id)),
              ),
            const SizedBox(height: 12),
            Text(
                'Øvelser med vekter blir 3 × 12. Øvelser uten vekter beholder målet fra programmet. Du kan endre øvelsene når som helst.',
                style: mutedText),
          ],
        ),
      );
}

class TestPage extends StatelessWidget {
  const TestPage({super.key});
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final p = store.plan;
    if (p == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('Starttest')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
              'Varm opp, og øk vekten til du finner den du klarer maks 10 ganger med god teknikk. '
              'Hvil 2–3 minutter mellom forsøkene. Skriv inn vekten, så trekker appen fra 15 %.',
              style: mutedText),
          const SizedBox(height: 8),
          Text(
              'Vekten legges inn på øvelsen i programmene dine. Når du klarer alle settene, øker den med omtrent 2,5 % neste uke, eller med én rep når økningen er for liten til å lastes på. '
              'Målet i uke 8 er å løfte omtrent 10-repsvekten din 12 ganger.',
              style: mutedText),
          const SizedBox(height: 8),
          Text('Alt lagres underveis, så du kan ta testen over flere dager.',
              style: mutedText),
          const SizedBox(height: 16),
          for (final e in p.weightExercises)
            Padding(
                key: ValueKey(e.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: _TestRow(p, e)),
          if (p.weightExercises.isEmpty)
            const Text('Programmet har ingen øvelser med vekter å teste.'),
          const SizedBox(height: 10),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Ferdig')),
        ],
      ),
    );
  }
}

class _TestRow extends StatefulWidget {
  final Plan plan;
  final Exercise ex;
  const _TestRow(this.plan, this.ex);
  @override
  State<_TestRow> createState() => _TestRowState();
}

class _TestRowState extends State<_TestRow> {
  late final c = TextEditingController(
      text: switch (widget.plan.tests[widget.ex.id]) {
    final v? => kgFmt(v),
    _ => '',
  });
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.plan.tests[widget.ex.id];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          ExerciseThumb(widget.ex),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.ex.name,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                  t == null
                      ? 'Ikke testet ennå'
                      : 'Start på 3 × 12 med ${kgFmt(workingWeight(t))} kg',
                  style: TextStyle(
                      fontSize: 14, color: t == null ? muted : good)),
              if (t != null)
                Text(
                    switch (raised(workingWeight(t), Plan.weeks - 1)) {
                      (final kg, final extra) =>
                        'Mål i uke 8: ${kgFmt(kg)} kg × ${12 + extra}'
                    },
                    style: mutedText),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 112,
            child: TextField(
              controller: c,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,4}([.,]\d{0,2})?')),
              ],
              onChanged: (v) => store.setTest(
                  widget.ex.id, double.tryParse(v.replaceAll(',', '.'))),
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabular),
              decoration: const InputDecoration(
                  labelText: '10 reps',
                  suffixText: 'kg',
                  isDense: true,
                  border: OutlineInputBorder()),
            ),
          ),
        ]),
      ),
    );
  }
}
