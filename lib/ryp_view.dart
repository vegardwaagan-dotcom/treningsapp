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

  Widget _phase(String weeks, int from, int to) => _box(surface, [
        (weeks, mutedText),
        (
          '${ryp.reps(from)} reps',
          const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)
        ),
        (
          '${ryp.percent[from]}–${ryp.percent[to]} %',
          TextStyle(color: accent, fontSize: 16, fontWeight: FontWeight.w600)
        ),
      ]);

  Widget _cell(String weeks, String sets, {bool drop = false}) =>
      _box(surface2, [
        (weeks, mutedText),
        (sets, const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        if (drop)
          (
            '+ droppsett',
            const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)
          ),
      ]);

  /// Linjene har fast høyde og krympes i bredden, så boksene blir like høye.
  Widget _box(Color color, List<(String, TextStyle)> lines) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            for (final (text, style) in lines)
              Builder(
                builder: (context) => SizedBox(
                  height: MediaQuery.textScalerOf(context)
                      .scale(style.fontSize! * 1.35),
                  child: FittedBox(
                      fit: BoxFit.scaleDown, child: Text(text, style: style)),
                ),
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

  Widget _exercise(BuildContext context, ProgramItem i) {
    final e = store.ex(i.exId);
    return Tile(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
        child: Column(children: [
          Row(children: [
            ExerciseThumb(e),
            const SizedBox(width: 14),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w600)),
                Text(_detail(i, e), style: mutedText),
              ]),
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
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (ryp.sport || i.slot == '' || e.kind != Kind.vekt)
                      _cell('Alle ukene', '${i.rypSets(ryp, 0)} sett')
                    else
                      for (final (n, s) in _phases.indexed) ...[
                        if (n > 0) const SizedBox(width: 8),
                        _cell(const ['Uke 1', 'Uke 2–3', 'Uke 4–6'][n],
                            '${i.rypSets(ryp, s)} sett',
                            drop: i.rypDrop(ryp, s)),
                      ],
                  ]),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
      for (final i in items)
        Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _exercise(context, i)),
      OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: const Text('Legg til valgfri øvelse')),
      if (items.any((i) => i.rypDrop(ryp, 9))) ...[
        const SizedBox(height: 12),
        Text(
            'Droppsett: ta av omtrent 40 % rett etter siste sett, og løft til tempoet faller.',
            style: mutedText),
      ],
    ]);
  }
}
