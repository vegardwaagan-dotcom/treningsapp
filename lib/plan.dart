import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'lift.dart';
import 'round.dart';
import 'data.dart';
import 'exercise_info.dart';
import 'program.dart';
import 'ryp.dart';
import 'ryp_view.dart';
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
          const SizedBox(height: 14),
          OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
              onPressed: () => openRound(
                  context,
                  // Runder fullført før 1.24 er ikke lagret.
                  store.rounds.where((r) => r.ended == p.ended).lastOrNull ??
                      Round.of(p, store.history)),
              child: const Text('Se hvor sterk du ble')),
          const SizedBox(height: 10),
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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 10, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text('Uke ${p.week} av ${p.weeks}',
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6))),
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
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        '${p.next.name}${p.round > 1 ? ', runde ${p.round}' : ''}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('Økt ${p.done % p.perWeek + 1} av ${p.perWeek} denne uka',
                        style: mutedText),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                        value: p.done / p.total,
                        minHeight: 10,
                        borderRadius: BorderRadius.circular(5),
                        backgroundColor: surface2),
                    const SizedBox(height: 18),
                    FilledButton(
                        onPressed: () => onStart(p),
                        child: const Text('Start neste økt')),
                    if (missing > 0) ...[
                      const SizedBox(height: 16),
                      Text(
                          missing == 1
                              ? '1 øvelse mangler starttest.'
                              : '$missing øvelser mangler starttest.',
                          style: mutedText),
                      const SizedBox(height: 8),
                      OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50)),
                          onPressed: () => openTest(context),
                          child: const Text('Ta starttesten')),
                    ],
                  ]),
            ),
          ]),
        ),
      ),
      const Heading('Øvelser i neste økt'),
      for (final i in p.next.items)
        Padding(
            padding: const EdgeInsets.only(bottom: 10), child: _NextTile(p, i)),
      if (p.ryp case final r?)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const IconTile(CupertinoIcons.heart_fill, Area.weight),
              const SizedBox(width: 14),
              Expanded(child: Text(r.cardio, style: mutedText)),
            ]),
          ),
        ),
      const SizedBox(height: 6),
      TextButton.icon(
          style: TextButton.styleFrom(minimumSize: const Size(0, 50)),
          onPressed: () => _reset(context),
          icon: const Icon(CupertinoIcons.arrow_counterclockwise, size: 20),
          label: const Text('Nullstill programmet')),
    ]);
  }
}

/// Én øvelse i neste økt. Vekten står rett under navnet, så blikket slipper å
/// følge en linje på tvers.
class _NextTile extends StatelessWidget {
  final Plan p;
  final ProgramItem i;
  const _NextTile(this.p, this.i);
  @override
  Widget build(BuildContext context) {
    final e = store.ex(i.exId);
    final t = store.planTarget(i.exId, inPlan: true);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          ExerciseThumb(e),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              if (t != null)
                Text('${kgFmt(t.$1)} kg',
                    style: TextStyle(
                        color: accent,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular))
              else if (e.kind == Kind.vekt)
                Text('Mangler starttest', style: mutedText),
              Text('${i.sets} sett × ${i.reps + (t?.$2 ?? 0)} ${e.unit}',
                  style: const TextStyle(fontSize: 17, fontFeatures: tabular)),
              if (p.drops(e)) Text('+ droppsett til slutt', style: mutedText),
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

  /// Øvelsene i hver variant, med endringene brukeren gjør her. Velges samme
  /// variant på nytt, beholdes øvelsene fra forrige runde.
  final _edited = <Ryp, List<ProgramItem>>{};
  List<ProgramItem> _items(Ryp r) => _edited[r] ??= store.plan?.ryp == r
      ? [for (final i in store.plan!.days.first.items) i.copy()]
      : rypItems(r);

  void _create() {
    if (ryp case final r?) {
      store.createRyp(r, _items(r));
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

  List<Widget> _rypInfo(Ryp r) => [
        const SizedBox(height: 12),
        Text(
            '${r.about} Hele kroppen 3 ganger i uka i 6 uker, og så en hvileuke før neste runde.',
            style: mutedText),
        const SizedBox(height: 16),
        RypView(r, _items(r), () => setState(() {})),
        const SizedBox(height: 8),
        Text(r.cardio, style: mutedText),
        const SizedBox(height: 8),
        Text(
            'Etter Release YOUR Potential fra Tech Nutrition. Blir det for tungt, kan du sette ned vekten i økta.',
            style: mutedText),
      ];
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
        child: Column(children: [
          Row(children: [
            ExerciseThumb(widget.ex),
            const SizedBox(width: 14),
            Expanded(
                child: Text(widget.ex.name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  t == null
                      ? 'Ikke testet ennå'
                      : r != null
                      ? 'Først: ${at(0)}'
                      : 'Start på 3 × 12 med ${kgFmt(workingWeight(t))} kg',
                  style: TextStyle(
                      fontSize: 16, color: t == null ? muted : good)),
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
            width: 128,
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
        ]),
      ),
    );
  }
}
