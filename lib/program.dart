import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'data.dart';
import 'ryp.dart';
import 'exercise_info.dart';
import 'ryp_view.dart';
import 'ui.dart';

void editProgram(BuildContext context, Program? p, {bool inPlan = false}) =>
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ProgramPage(original: p, inPlan: inPlan)));

class ProgramPage extends StatefulWidget {
  final Program? original;

  /// Redigerer en dag i planen i stedet for programlista.
  final bool inPlan;
  const ProgramPage({super.key, this.original, this.inPlan = false});
  @override
  State<ProgramPage> createState() => _ProgramPageState();
}

class _ProgramPageState extends State<ProgramPage> {
  late final Program p = widget.original?.copy() ?? Program(newId(), '', []);
  late final name = TextEditingController(text: p.name);
  bool dirty = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  /// RYP bestemmer sett og reps selv for øvelser med vekter.
  Ryp? get ryp => widget.inPlan ? store.plan?.ryp : null;
  bool _fixed(ProgramItem i) =>
      ryp != null &&
      store.ex(i.exId).kind == Kind.vekt;

  void _change(VoidCallback f) => setState(() {
        f();
        dirty = true;
      });

  void _save() {
    if (p.items.isEmpty) return toast(context, 'Legg til minst én øvelse.');
    p.name = name.text.trim().isEmpty ? 'Mitt program' : name.text.trim();
    final list = widget.inPlan ? store.plan!.days : store.programs;
    final i = list.indexWhere((x) => x.id == p.id);
    if (i < 0) {
      list.insert(0, p);
    } else {
      list[i] = p;
    }
    store.save();
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Slette programmet?',
        'Fullførte økter blir liggende i historikken.', 'Slett',
        destructive: true)) {
      return;
    }
    store.programs.removeWhere((x) => x.id == p.id);
    store.save();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (popped, _) async {
          if (popped) return;
          final nav = Navigator.of(context);
          if (await confirm(context, 'Forkaste endringene?',
              'Endringene i programmet er ikke lagret.', 'Forkast',
              destructive: true)) {
            nav.pop();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title:
                Text(widget.original == null ? 'Nytt program' : 'Rediger program'),
            actions: [
              if (widget.original != null && !widget.inPlan)
                IconButton(
                    tooltip: 'Slett program',
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline)),
              TextButton(onPressed: _save, child: const Text('Lagre')),
              const SizedBox(width: 8),
            ],
          ),
          body: ReorderableListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            buildDefaultDragHandles: false,
            onReorderItem: (a, b) =>
                _change(() => p.items.insert(b, p.items.removeAt(a))),
            header: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextField(
                controller: name,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => _change(() {}),
                decoration: const InputDecoration(
                    labelText: 'Navn', border: OutlineInputBorder()),
              ),
            ),
            footer: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () async {
                final r = ryp;
                final e = r == null
                    ? await pickExercise(context)
                    : await pickNew(context, p.items);
                if (e == null) return;
                if (r != null) {
                  return _change(() => p.items.add(rypExtra(e, r)));
                }
                _change(() => p.items.add(ProgramItem(
                    e.id,
                    3,
                    e.kind == Kind.tid ? 30 : widget.inPlan ? 12 : 10,
                    90)));
              },
              icon: const Icon(Icons.add),
              label: const Text('Legg til øvelse'),
            ),
            children: [
              for (final (n, i) in p.items.indexed)
                Padding(
                  key: ObjectKey(i),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 4, 12),
                      child: Column(children: [
                        Row(children: [
                          Padding(
                              padding:
                                  const EdgeInsets.only(top: 6, right: 12),
                              child: ExerciseThumb(store.ex(i.exId))),
                          Expanded(
                              child: Text(store.ex(i.exId).name,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600))),
                          IconButton(
                              tooltip: 'Fjern øvelse',
                              onPressed: () =>
                                  _change(() => p.items.removeAt(n)),
                              icon: Icon(Icons.close, color: muted)),
                          ReorderableDragStartListener(
                              index: n,
                              child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child:
                                      Icon(Icons.drag_handle, color: muted))),
                        ]),
                        Row(children: [
                          if (!_fixed(i) || i.slot == '')
                          _Stepper('Sett', '${i.sets}',
                              (d) => _change(() => i.sets = (i.sets + d).clamp(1, 12))),
                          if (!_fixed(i))
                          _Stepper(cap(store.ex(i.exId).unit), '${i.reps}', (d) {
                            final step =
                                store.ex(i.exId).kind == Kind.tid ? 5 : 1;
                            _change(() =>
                                i.reps = (i.reps + d * step).clamp(1, 600));
                          }),
                          _Stepper(
                              'Hvile',
                              mmss(i.rest),
                              (d) => _change(
                                  () => i.rest = (i.rest + d * 15).clamp(0, 600))),
                          if (ryp case final r?)
                            TextButton(
                                onPressed: () async {
                                  final e = await pickNew(context, p.items,
                                      muscle: store.ex(i.exId).muscle);
                                  if (e != null) _change(() => i.swap(e, r));
                                },
                                child: const Text('Bytt')),
                        ]),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _Stepper extends StatelessWidget {
  final String label, value;
  final void Function(int) onStep;
  const _Stepper(this.label, this.value, this.onStep);
  Widget _btn(IconData i, int d, String tip) => IconButton(
      tooltip: tip,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
      padding: EdgeInsets.zero,
      onPressed: () => onStep(d),
      icon: Icon(i, size: 20));
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(label, style: TextStyle(color: muted, fontSize: 13)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              _btn(Icons.remove, -1, 'Mindre'),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 34),
                child: Text(value,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        fontFeatures: tabular)),
              ),
              _btn(Icons.add, 1, 'Mer'),
            ]),
          ),
        ]),
      );
}

Future<Exercise?> pickExercise(BuildContext context, {String? muscle}) =>
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => PickerPage(muscle: muscle)));

class PickerPage extends StatefulWidget {
  /// Muskelgruppa lista åpnes på.
  final String? muscle;
  const PickerPage({super.key, this.muscle});
  @override
  State<PickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends State<PickerPage> {
  String q = '';
  late String? muscle = widget.muscle; // null viser alle

  Future<void> _new() async {
    final e = await showDialog<Exercise>(
        context: context, builder: (_) => _NewExercise(q.trim()));
    if (e == null || !mounted) return;
    store.custom.add(e);
    store.save();
    Navigator.pop(context, e);
  }

  @override
  Widget build(BuildContext context) {
    final hits = store.exercises
        .where((e) => muscle == null || e.muscle == muscle)
        .where((e) =>
            e.name.toLowerCase().contains(q.trim().toLowerCase()) ||
            e.muscle.toLowerCase().contains(q.trim().toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: const InputDecoration(
              hintText: 'Søk etter øvelse eller muskel',
              border: InputBorder.none),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: WheelField<String?>(
                label: 'Muskelgruppe',
                options: {null: 'Alle', for (final m in muscles) m: m},
                value: muscle,
                onChanged: (m) => setState(() => muscle = m)),
          ),
        ),
      ),
      body: ListView(
        // Ny nøkkel gir ny liste, så den starter øverst når filteret endres.
        key: ValueKey(muscle),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
              leading: Icon(Icons.add, color: accent),
              title: const Text('Lag en ny øvelse'),
              onTap: _new),
          for (final m in muscles)
            if (hits.any((e) => e.muscle == m)) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(m,
                    style: TextStyle(
                        color: muted, fontWeight: FontWeight.w600)),
              ),
              for (final e in hits.where((e) => e.muscle == m))
                ListTile(
                    leading: ExerciseThumb(e),
                    title: Text(e.name),
                    onTap: () => Navigator.pop(context, e)),
            ],
        ],
      ),
    );
  }
}

class _NewExercise extends StatefulWidget {
  final String name;
  const _NewExercise(this.name);
  @override
  State<_NewExercise> createState() => _NewExerciseState();
}

class _NewExerciseState extends State<_NewExercise> {
  late final name = TextEditingController(text: widget.name);
  String muscle = muscles.first;
  Kind kind = Kind.vekt;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Ny øvelse'),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Navn')),
          const SizedBox(height: 8),
          WheelField(
              label: 'Muskelgruppe',
              inCard: true,
              options: {for (final m in muscles) m: m},
              value: muscle,
              onChanged: (v) => setState(() => muscle = v)),
          WheelField(
              label: 'Måles i',
              inCard: true,
              options: const {
                Kind.vekt: 'Kilo og reps',
                Kind.kropp: 'Bare reps',
                Kind.tid: 'Sekunder',
              },
              value: kind,
              onChanged: (v) => setState(() => kind = v)),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Avbryt')),
          TextButton(
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context,
                      Exercise(newId(), name.text.trim(), muscle, kind)),
              child: const Text('Legg til')),
        ],
      );
}
