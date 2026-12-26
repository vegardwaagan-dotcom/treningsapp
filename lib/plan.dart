import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'data.dart';
import 'exercise_info.dart';
import 'program.dart';
import 'ryp.dart';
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
    if (await confirm(context, 'Avslutte ${store.plan!.title}?',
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

  Future<void> _nextRound(BuildContext context) async {
    final picked = await pickWheel(
        context,
        'Vekter i neste runde',
        const {
          'opp': 'Øk litt (1–5 kg)',
          'samme': 'Samme vekter',
          'test': 'Ta en ny starttest',
        },
        'opp');
    if (picked == null) return;
    store.nextRound(
        raise: switch (picked.first) { 'opp' => true, 'samme' => false, _ => null });
    if (picked.first == 'test' && context.mounted) openTest(context);
  }

  /// Hvileuka etter en runde med RYP.
  Widget _rest(BuildContext context, Plan p) {
    final until = p.ended?.add(const Duration(days: 7));
    final resting = until != null && until.isAfter(DateTime.now());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(resting ? 'Hvileuke' : 'Klar for runde ${p.round + 1}',
              style: titleText),
          const SizedBox(height: 4),
          Text(
              'Runde ${p.round} av ${p.title} er fullført. '
              '${resting ? 'Ta fri fra styrketrening til ${dayFmt(until)}. Rolig kondisjon går fint.' : 'Etter en uke uten styrke kan du begynne på nytt.'}',
              style: mutedText),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () => _nextRound(context),
              child: Text('Start runde ${p.round + 1}')),
          const SizedBox(height: 4),
          TextButton(
              onPressed: () => openPlanSetup(context),
              child: const Text('Velg et annet program')),
        ]),
      ),
    );
  }

  Future<void> _edit(BuildContext context, Plan p) async {
    if (p.days.length == 1) {
      return editProgram(context, p.days.single, inPlan: true);
    }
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
    if (p != null && p.finished && p.ryp != null) return _rest(context, p);
    if (p == null || p.finished) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p == null ? 'Følg et program' : '8 uker fullført!',
                style: titleText),
            const SizedBox(height: 4),
            Text(
                p == null
                    ? 'Velg mellom RYP og 8-ukersprogrammet. Ta en starttest, så regner appen ut vektene for hver økt.'
                    : 'Du har gjort alle ${p.total} øktene. Ta en ny starttest for å se hvor mye sterkere du er blitt.',
                style: mutedText),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => openPlanSetup(context),
                child: Text(p == null ? 'Sett opp' : 'Start på nytt')),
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
                child: Text('Uke ${p.week} av ${p.weeks}', style: titleText)),
            MenuButton(tooltip: 'Valg for ${p.title}', items: [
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
                  'Økt ${p.done % p.perWeek + 1} av ${p.perWeek} denne programuka: ${p.next.name}${p.round > 1 ? ', runde ${p.round}' : ''}',
                  style: mutedText),
              const SizedBox(height: 8),
              for (final i in p.next.items)
                if (store.planTarget(i.exId, inPlan: true)
                    case (final kg, final extra)?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Expanded(child: Text(store.ex(i.exId).name)),
                      const SizedBox(width: 8),
                      Expanded(
                          flex: p.ryp == null ? 0 : 1,
                          child: Text(
                          p.ryp == null
                              ? '${kgFmt(kg)} kg × ${i.reps + extra}'
                              : '${i.sets} × ${i.reps}${p.drops(store.ex(i.exId)) ? ' + D' : ''}  ${kgFmt(kg)} kg',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: tabular))),
                    ]),
                  ),
              if (p.ryp case final r?) ...[
                if (p.next.items.any((i) => p.drops(store.ex(i.exId)))) ...[
                  const SizedBox(height: 6),
                  Text('D betyr droppsett til slutt.', style: mutedText),
                ],
                const SizedBox(height: 6),
                Text(r.cardio, style: mutedText),
              ],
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
  Ryp? ryp = store.plan == null ? Ryp.grunn : store.plan!.ryp;

  void _create() {
    if (ryp case final r?) {
      store.createRyp(r);
    } else {
      store.createPlan(
          store.programs.where((p) => chosen.contains(p.id)).toList(), perWeek);
    }
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const TestPage()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Velg program')),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
              onPressed: ryp == null && chosen.isEmpty ? null : _create,
              child: const Text('Videre til starttesten')),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const SizedBox(height: 8),
            WheelField<Ryp?>(
                label: 'Program',
                options: {
                  for (final r in Ryp.values) r: r.title,
                  null: '8-ukersprogram',
                },
                value: ryp,
                onChanged: (v) => setState(() => ryp = v)),
            if (ryp case final r?) ..._rypInfo(r) else ...[
            const Heading('Økter per uke'),
            WheelField(
                label: 'Antall',
                options: {for (var n = 2; n <= 5; n++) n: '$n økter'},
                value: perWeek,
                onChanged: (v) => setState(() => perWeek = v)),
            const SizedBox(height: 8),
            Text('${perWeek * 8} økter til sammen. Ukesmålet ditt settes til $perWeek.',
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
          ],
        ),
      );

  List<Widget> _rypInfo(Ryp r) {
    Widget line(String name, List<String> cells, {bool head = false}) {
      final style = head ? mutedText : const TextStyle(fontFeatures: tabular);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(flex: 5, child: Text(name, style: style)),
          for (final (i, c) in cells.indexed)
            Expanded(
                flex: i == 2 ? 4 : 3, // plass til droppsett
                child: Text(c, textAlign: TextAlign.right, style: style)),
        ]),
      );
    }

    // Første økt i hver fase.
    final phases = r.sport ? [0] : [0, 3, 9];
    return [
      const SizedBox(height: 12),
      Text(
          '${r.about} Hele kroppen 3 ganger i uka i 6 uker, og så en hvileuke før neste runde.',
          style: mutedText),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(children: [
            line('Uke', r.sport ? ['1–6'] : ['1', '2–3', '4–6'], head: true),
            for (final x in r.rows)
              line(store.ex(x.exId).name, [
                for (final s in phases)
                  '${r.sets(x.exId, x.muscle, s)} × ${r.reps(s)}${r.drop(x.exId, x.muscle, s) && !r.sport ? '+D' : ''}'
              ]),
            if (!r.sport)
              line(store.ex('situps').name, ['2 × 15', '2 × 15', '2 × 15']),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Text(
          '${r.sport ? 'Vektene regnes ut fra det du klarer 4 ganger, og øker 6 % hver uke.' : 'Vektene regnes ut fra det du klarer 10 ganger. Første økt er på ${r.percent.first} %, og den siste på ${r.percent.last} %. D er droppsett: ta av omtrent 40 % rett etter siste sett og fortsett.'} '
          'Blir det for tungt, kan du sette ned vekten i økta.',
          style: mutedText),
      const SizedBox(height: 8),
      Text(r.cardio, style: mutedText),
      const SizedBox(height: 8),
      Text(
          'Etter Release YOUR Potential fra Tech Nutrition. Du kan bytte øvelser når som helst.',
          style: mutedText),
    ];
  }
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
              'Varm opp, og øk vekten til du finner den du klarer maks ${p.ryp?.testReps ?? 10} ganger med god teknikk. '
              'Hvil 2–3 minutter mellom forsøkene. ${p.ryp == null ? 'Skriv inn vekten, så trekker appen fra 15 %.' : 'Er du i tvil, velg den laveste vekten.'}',
              style: mutedText),
          const SizedBox(height: 8),
          Text(
              p.ryp != null
              ? 'Appen regner ut vekten for alle de 18 øktene. De første øktene skal kjennes lette, og vekten øker jevnt til siste uke.'
              : 'Vekten legges inn på øvelsen i programmene dine. Når du klarer alle settene, øker den med omtrent 2,5 % neste uke, eller med én rep når økningen er for liten til å lastes på. '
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
    final r = widget.plan.ryp;
    String at(int s) =>
        '${kgFmt(loadable(t! * r!.factor(s)))} kg × ${r.reps(s)}';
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
                      : r != null
                      ? 'Først: ${at(0)}'
                      : 'Start på 3 × 12 med ${kgFmt(workingWeight(t))} kg',
                  style: TextStyle(
                      fontSize: 14, color: t == null ? muted : good)),
              if (t != null)
                Text(
                    r != null ? 'Sist: ${at(17)}' : switch (raised(workingWeight(t), widget.plan.weeks - 1)) {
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
              decoration: InputDecoration(
                  labelText: '${r?.testReps ?? 10} reps',
                  suffixText: 'kg',
                  isDense: true,
                  border: const OutlineInputBorder()),
            ),
          ),
        ]),
      ),
    );
  }
}
