import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'exercise_info.dart';
import 'glass.dart';
import 'program.dart';
import 'ryp.dart';
import 'ui.dart';

/// Lar brukeren velge en øvelse som ikke alt er i [items].
Future<Exercise?> pickNew(BuildContext context, List<ProgramItem> items,
    {String? muscle}) async {
  final e = await pickExercise(context, muscle: muscle);
  if (e == null || !context.mounted) return null;
  if (items.any((i) => i.exId == e.id)) {
    toast(context, '${e.name} er allerede i programmet.');
    return null;
  }
  return e;
}

/// Fasene og øvelsene i et RYP-program, med bytte, fjerning og valgfrie
/// øvelser. Endrer [items] direkte og sier fra med [onChanged].
class RypView extends StatelessWidget {
  final Ryp ryp;
  final List<ProgramItem> items;
  final VoidCallback onChanged;
  const RypView(this.ryp, this.items, this.onChanged, {super.key});

  /// Første økt i hver fase.
  List<int> get _phases => ryp.sport ? const [0] : const [0, 3, 9];

  bool get _changed {
    final o = rypItems(ryp);
    if (o.length != items.length) return true;
    for (final (n, i) in items.indexed) {
      if (i.exId != o[n].exId || i.slot != o[n].slot || i.sets != o[n].sets) {
        return true;
      }
    }
    return false;
  }

  Future<void> _swap(BuildContext context, ProgramItem i) async {
    final e =
        await pickNew(context, items, muscle: store.ex(i.exId).muscle);
    if (e == null) return;
    i.swap(e, ryp);
    onChanged();
  }

  Future<void> _add(BuildContext context) async {
    final e = await pickNew(context, items);
    if (e == null) return;
    items.add(rypExtra(e, ryp));
    onChanged();
  }

  Future<void> _sets(BuildContext context, ProgramItem i) async {
    final n = await pickWheel(context, 'Antall sett',
        {for (var n = 1; n <= 6; n++) n: '$n sett'}, i.sets);
    if (n == null) return;
    i.sets = n.first;
    onChanged();
  }

  Widget _phase(String weeks, int from, int to) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
              color: surface, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Text(weeks, textAlign: TextAlign.center, style: mutedText),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${ryp.reps(from)} reps',
                  style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabular)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${ryp.percent[from]}–${ryp.percent[to]} %',
                  style: TextStyle(
                      color: accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: tabular)),
            ),
          ]),
        ),
      );

  String _detail(ProgramItem i, Exercise e) => [
        if (i.slot == '' && i.exId != 'situps') 'Valgfri',
        if (i.slot case final s? when s != '' && s != i.exId)
          'For ${store.ex(s).name.toLowerCase()}',
        if (e.kind != Kind.vekt)
          '${i.reps} ${e.unit} hver uke'
        else if (i.slot == '' || i.slot == i.exId)
          e.muscle,
      ].join(', ');

  Widget _exercise(BuildContext context, ProgramItem i, double cell) {
    final e = store.ex(i.exId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 2, 8),
      child: Row(children: [
        SizedBox(width: 42, child: FittedBox(child: ExerciseThumb(e))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.name,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            Text(_detail(i, e), style: TextStyle(color: muted, fontSize: 13)),
          ]),
        ),
        for (final s in _phases)
          SizedBox(
            width: cell,
            child: Text.rich(
              TextSpan(
                  text: '${i.rypSets(ryp, s)}',
                  children: [
                    if (i.rypDrop(ryp, s))
                      TextSpan(
                          text: '+D',
                          style: TextStyle(color: accent, fontSize: 13)),
                  ]),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabular),
            ),
          ),
        MenuButton(tooltip: 'Valg for ${e.name}', items: [
          MenuChoice('Bytt øvelse', CupertinoIcons.arrow_2_squarepath,
              () => _swap(context, i)),
          if (i.slot == '' || e.kind != Kind.vekt)
            MenuChoice('Antall sett', CupertinoIcons.number,
                () => _sets(context, i)),
          if (items.length > 1)
            MenuChoice('Fjern øvelsen', CupertinoIcons.trash, () {
              items.remove(i);
              onChanged();
            }, destructive: true),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cell = MediaQuery.textScalerOf(context).scale(ryp.sport ? 44 : 37);
    final head = TextStyle(color: muted, fontSize: 13);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (ryp.sport)
            _phase('Uke 1–6', 0, 17)
          else ...[
            _phase('Uke 1', 0, 2),
            const SizedBox(width: 8),
            _phase('Uke 2–3', 3, 8),
            const SizedBox(width: 8),
            _phase('Uke 4–6', 9, 17),
          ],
        ]),
      ),
      const SizedBox(height: 6),
      Text(
          'Prosenten er av vekten du klarer ${ryp.testReps} ganger, og den øker ${ryp.sport ? 'hver uke' : 'gjennom ukene'}.',
          style: mutedText),
      Heading('Øvelser',
          trailing: _changed
              ? TextButton(
                  onPressed: () {
                    items
                      ..clear()
                      ..addAll(rypItems(ryp));
                    onChanged();
                  },
                  child: const Text('Tilbakestill'))
              : null),
      Card(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 2, 2),
            child: Row(children: [
              Expanded(child: Text('Sett i uke', style: head)),
              for (final w in ryp.sport ? ['1–6'] : ['1', '2–3', '4–6'])
                SizedBox(
                    width: cell,
                    child: Text(w, textAlign: TextAlign.center, style: head)),
              const SizedBox(width: 48),
            ]),
          ),
          for (final (n, i) in items.indexed) ...[
            if (n > 0) Divider(height: 1, indent: 64, color: surface2),
            _exercise(context, i, cell),
          ],
          const SizedBox(height: 4),
        ]),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: const Text('Legg til valgfri øvelse')),
      if (items.any((i) => i.rypDrop(ryp, 9))) ...[
        const SizedBox(height: 12),
        Text(
            '+D er droppsett: ta av omtrent 40 % rett etter siste sett, og løft til tempoet faller.',
            style: mutedText),
      ],
    ]);
  }
}
