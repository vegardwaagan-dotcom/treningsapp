import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'data.dart';
import 'exercise_info.dart';
import 'lift.dart';
import 'plates.dart';
import 'program.dart';
import 'ui.dart';

void openWorkout(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(
        settings: const RouteSettings(name: 'okt'),
        builder: (_) => const WorkoutPage()));

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});
  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  @override
  void initState() {
    super.initState();
    native('keepOn', true);
  }

  @override
  void dispose() {
    native('keepOn', false);
    super.dispose();
  }

  Future<void> _finish(Workout w) async {
    final all = w.exs.expand((e) => e.sets);
    final left = all.where((s) => !s.done).length;
    if (left == all.length) {
      return toast(context, 'Kryss av minst ett sett før du fullfører.');
    }
    if (left > 0 &&
        !await confirm(
            context,
            'Fullføre økta?',
            '$left sett er ikke krysset av og blir ikke lagret.',
            'Fullfør')) {
      return;
    }
    if (!mounted) return;
    final prs = store.finishWorkout();
    final done = store.history.last;
    final nav = Navigator.of(context);
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bra jobba!'),
        content: Text([
          '${done.doneSets.length} sett på ${done.duration.inMinutes} min.',
          if (done.volume > 0) 'Du løftet ${thousands(done.volume)} kg totalt.',
          if (prs.isNotEmpty) '\nNy rekord: ${prs.join(', ')}',
        ].join('\n')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Ferdig'))
        ],
      ),
    );
    if (mounted) await offerEase(context, done);
    nav.pop();
  }

  Future<void> _discard() async {
    if (!await confirm(context, 'Forkaste økta?',
        'Ingenting fra denne økta blir lagret.', 'Forkast',
        destructive: true)) {
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    store.discardWorkout();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final w = store.active;
          if (w == null) return const Scaffold();
          return Scaffold(
            appBar: AppBar(
              title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    _Elapsed(w.start),
                  ]),
              actions: [
                IconButton(
                    tooltip: 'Forkast økta',
                    onPressed: _discard,
                    icon: const Icon(Icons.delete_outline)),
                TextButton(
                    onPressed: () => _finish(w), child: const Text('Fullfør')),
                const SizedBox(width: 8),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
              children: [
                for (final e in w.exs)
                  Padding(
                      key: ObjectKey(e),
                      padding: const EdgeInsets.only(bottom: 18),
                      child: _ExCard(w, e)),
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () async {
                    final e = await pickExercise(context);
                    if (e == null) return;
                    w.exs.add(store.buildEx(ProgramItem(
                        e.id, 3, e.kind == Kind.tid ? 30 : 10, 90)));
                    store.saveActive();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Legg til øvelse'),
                ),
              ],
            ),
            bottomNavigationBar:
                store.restEnd == null ? null : const _RestBar(),
          );
        },
      );
}

class _Elapsed extends StatefulWidget {
  final DateTime start;
  const _Elapsed(this.start);
  @override
  State<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends State<_Elapsed> {
  late final Timer t =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  @override
  void initState() {
    super.initState();
    t;
  }

  @override
  void dispose() {
    t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
      mmss(DateTime.now().difference(widget.start).inSeconds),
      style: TextStyle(
          fontSize: 16, color: muted, fontFeatures: tabular));
}

class _RestBar extends StatelessWidget {
  const _RestBar();
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final left = store.restLeft.clamp(0, 9999);
    return Material(
      color: surface2,
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LinearProgressIndicator(
              value: store.restTotal == 0 ? 0 : left / store.restTotal,
              minHeight: 4,
              backgroundColor: surface),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Hvile ${mmss(left)}',
                    style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        fontFeatures: tabular)),
              ),
              const SizedBox(height: 8),
              Row(children: [
                for (final (n, (label, onTap)) in [
                  ('−15 s', () => store.adjustRest(-15)),
                  ('+15 s', () => store.adjustRest(15)),
                  ('Hopp over', store.stopRest),
                ].indexed) ...[
                  if (n > 0) const SizedBox(width: 8),
                  Expanded(
                    flex: n == 2 ? 4 : 3,
                    child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 50),
                            padding: const EdgeInsets.symmetric(horizontal: 8)),
                        onPressed: onTap,
                        child: FittedBox(
                            fit: BoxFit.scaleDown, child: Text(label))),
                  ),
                ],
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ExCard extends StatelessWidget {
  final Workout w;
  final WorkoutEx e;
  const _ExCard(this.w, this.e);

  Future<void> _lower(BuildContext context, double planned) async {
    final all = lighter(planned);
    // Foreslår omtrent ti prosent ned.
    final suggested = all.skip(1).reduce((a, b) =>
        (a - planned * .9).abs() <= (b - planned * .9).abs() ? a : b);
    final picked = await pickWheel(
        context,
        'Sett ned vekten',
        {
          for (final kg in all)
            kg: kg == planned ? '${kgFmt(kg)} kg (som nå)' : '${kgFmt(kg)} kg'
        },
        e.lowered ?? suggested);
    if (picked != null) store.lower(e, picked.first);
  }

  /// Settet som står for tur: det neste i øvelser som er begynt på, ellers det
  /// aller første i økta.
  SetLog? get _current {
    // Oppvarmingen er forbi når det første ordentlige settet er tatt.
    SetLog? next(WorkoutEx x) => [
          if (!x.sets.any((s) => s.done)) ...x.warmup,
          ...x.sets
        ].where((s) => !s.done).firstOrNull;
    bool begun(WorkoutEx x) =>
        [...x.warmup, ...x.sets].any((s) => s.done) && next(x) != null;
    if (w.exs.any(begun)) return begun(e) ? next(e) : null;
    final first = w.exs.where((x) => next(x) != null).firstOrNull;
    return identical(first, e) ? next(e) : null;
  }

  @override
  Widget build(BuildContext context) {
    final ex = store.ex(e.exId);
    final prev = store.last(e.exId);
    final t = store.planTarget(e.exId, inPlan: w.plan), p = store.plan;
    final ryp = t != null && w.plan ? p!.ryp : null;
    // Planen styrer økningen for øvelser som er testet.
    final kg = t == null ? store.suggestion(e) : null;
    final lowered = e.lowered;
    final hint = t != null && lowered != null
        ? 'Satt ned fra ${kgFmt(t.$1)} til ${kgFmt(lowered)} kg. Programmet fortsetter derfra.'
        : ryp != null
        ? 'Uke ${p!.week}: ${(ryp.factor(p.done) * 100).round()} % av ${ryp.testReps}-repsvekten.'
        : t != null && w.plan
        ? 'Uke ${p!.week}: ${kgFmt(t.$1)} kg × ${e.target}. ${p.level(e.exId) == 0 ? 'Dette er startvekten.' : 'Du startet på ${kgFmt(p.weights[e.exId]!)} kg.'}'
        : t != null
            ? 'Vekten er hentet fra 8-ukersprogrammet.'
            : kg != null
                ? 'Du klarte alle settene sist. Prøv ${kgFmt(kg)} kg.'
                : null;
    final current = _current;
    final note = store.notes[e.exId];
    final load = (current ??
            e.sets.where((s) => !s.done).firstOrNull ??
            e.sets.lastOrNull)
        ?.kg;
    final bar = ex.kind == Kind.vekt ? barFor(ex) : 0.0;
    final on = load == null || bar == 0
        ? null
        : platesFor(load, bar, store.plates);
    final head = TextStyle(color: muted, fontSize: 15);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Padding(
                padding: const EdgeInsets.only(top: 6, right: 12, bottom: 6),
                child: ExerciseThumb(ex)),
            Expanded(
                child: Text(ex.name,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700))),
            MenuButton(tooltip: 'Valg for ${ex.name}', items: [
              MenuChoice(note == null ? 'Skriv et notat' : 'Endre notatet',
                  CupertinoIcons.square_pencil, () => editNote(context, ex)),
              if (ex.kind == Kind.vekt)
                MenuChoice('Skiver på stanga', Icons.fitness_center,
                    () => showPlates(context, ex, load)),
              if (e.sets.length > 1)
                MenuChoice('Fjern siste sett', CupertinoIcons.minus_circle, () {
                  e.sets.removeLast();
                  store.saveActive();
                }),
              MenuChoice('Fjern øvelsen', CupertinoIcons.trash, () {
                w.exs.remove(e);
                store.saveActive();
              }, destructive: true),
            ]),
          ]),
          Text('Mål: ${e.target} ${ex.unit}, hvile ${mmss(e.rest)}',
              style: mutedText),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(hint,
                  style: TextStyle(color: good, fontSize: 16)),
            ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 6),
              child: Material(
                color: surface2,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => editNote(context, ex),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Icon(CupertinoIcons.square_pencil, color: accent),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(note,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                ),
              ),
            ),
          if (e.warmup.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Oppvarming',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            for (final (n, s) in e.warmup.indexed)
              _WarmupRow(n, s, identical(s, current)),
          ],
          if (e.sets.any((s) => s.drop))
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Text(
                  'D er droppsett: ta av omtrent 40 % rett etter siste sett, og løft til tempoet faller.',
                  style: mutedText),
            ),
          if (on != null)
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => showPlates(context, ex, load),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Skiver per side, ${kgFmt(load!)} kg',
                                style: mutedText),
                            Text(
                                on.$1.isEmpty
                                    ? 'Bare stanga'
                                    : '${platesText(on.$1)} kg${on.$2 > 0 ? ' (går ikke helt opp)' : ''}',
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: tabular)),
                          ]),
                    ),
                    Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(children: [
            const SizedBox(width: 38),
            Expanded(flex: 6, child: Text('Sist', style: head)),
            if (ex.kind == Kind.vekt)
              Expanded(
                  flex: 8,
                  child: Text('Kg', style: head, textAlign: TextAlign.center)),
            Expanded(
                flex: 6,
                child: Text(cap(ex.unit),
                    style: head, textAlign: TextAlign.center)),
            const SizedBox(width: 52),
          ]),
          for (final (n, s) in e.sets.indexed)
            _SetRow(
                key: ObjectKey(s),
                n: n,
                current: identical(s, current),
                e: e,
                s: s,
                ex: ex,
                prev: prev != null && n < prev.sets.length
                    ? prev.sets[n]
                    : null),
          Wrap(children: [
            TextButton.icon(
              onPressed: () {
                // Nye sett kommer før droppsettet.
                final i = e.sets.lastIndexWhere((s) => !s.drop);
                final l = e.sets[i < 0 ? e.sets.length - 1 : i];
                e.sets.insert(i + 1, SetLog(kg: l.kg, reps: l.reps));
                store.saveActive();
              },
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Legg til sett'),
            ),
            if (t != null && lighter(t.$1).length > 1)
              TextButton.icon(
                onPressed: () => _lower(context, t.$1),
                icon: const Icon(CupertinoIcons.arrow_down, size: 18),
                label: const Text('For tungt?'),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// Et oppvarmingssett: bare til å krysse av, uten hvile.
class _WarmupRow extends StatelessWidget {
  final int n;
  final SetLog s;
  final bool current;
  const _WarmupRow(this.n, this.s, this.current);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 3, 0, 3),
        decoration: BoxDecoration(
            color: current ? palette.selected : null,
            borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Expanded(
            child: Text('${kgFmt(s.kg ?? 0)} kg × ${s.reps}',
                style: TextStyle(
                    color: s.done ? muted : ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    fontFeatures: tabular)),
          ),
          SizedBox(
            width: 52,
            child: IconButton(
              tooltip:
                  '${s.done ? 'Angre' : 'Fullfør'} oppvarming ${n + 1}',
              iconSize: 32,
              onPressed: () {
                HapticFeedback.selectionClick();
                s.done = !s.done;
                store.saveActive();
              },
              icon: Icon(
                  s.done ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: s.done ? good : muted),
            ),
          ),
        ]),
      );
}

class _SetRow extends StatefulWidget {
  final int n;
  final WorkoutEx e;
  final SetLog s;
  final Exercise ex;
  final SetLog? prev;

  /// Settet som står for tur, får farget bakgrunn.
  final bool current;
  const _SetRow(
      {super.key,
      required this.n,
      required this.e,
      required this.s,
      required this.ex,
      this.prev,
      this.current = false});
  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  late final kg = TextEditingController(text: _kgText);
  late final reps = TextEditingController(text: '${widget.s.reps ?? ''}');

  String get _kgText => widget.s.kg == null ? '' : kgFmt(widget.s.kg!);
  static double? _parse(String v) => double.tryParse(v.replaceAll(',', '.'));

  @override
  void didUpdateWidget(_SetRow old) {
    super.didUpdateWidget(old);
    // Vekten kan være fylt inn fra settet over.
    if (_parse(kg.text) != widget.s.kg) kg.text = _kgText;
  }

  @override
  void dispose() {
    kg.dispose();
    reps.dispose();
    super.dispose();
  }

  void _toggle() {
    final s = widget.s;
    if (!s.done) {
      if ((s.reps ?? 0) <= 0 || (widget.ex.kind == Kind.vekt && s.kg == null)) {
        return toast(
            context,
            widget.ex.kind == Kind.vekt
                ? 'Fyll inn kg og reps først.'
                : 'Fyll inn ${widget.ex.unit} først.');
      }
      FocusScope.of(context).unfocus();
      HapticFeedback.mediumImpact();
      s.done = true;
      for (final x in widget.e.sets.skip(widget.n + 1)) {
        if (!x.done && x.kg == null && s.kg != null) {
          x.kg = x.drop && !s.drop ? dropWeight(s.kg!) : s.kg;
        }
      }
      final next = widget.e.sets.elementAtOrNull(widget.n + 1);
      if (next != null && next.drop && !next.done) {
        store.stopRest(); // droppsettet tas uten hvile
      } else if (store.active!.exs.expand((e) => e.sets).any((x) => !x.done)) {
        store.startRest(widget.e.rest);
      } else {
        store.stopRest();
      }
    } else {
      s.done = false;
    }
    store.saveActive();
  }

  Widget _field(TextEditingController c, String label, bool decimal,
          void Function(String) onChanged) =>
      Expanded(
        flex: decimal ? 8 : 6,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          // Større enn dette får ikke «102,5» plass.
          child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: TextField(
            controller: c,
            onChanged: (v) {
              onChanged(v);
              store.saveActive();
            },
            onTap: () => c.selection =
                TextSelection(baseOffset: 0, extentOffset: c.text.length),
            textAlign: TextAlign.center,
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                  RegExp(decimal ? r'^\d{0,4}([.,]\d{0,2})?' : r'^\d{0,4}')),
            ],
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                fontFeatures: tabular),
            decoration: InputDecoration(
              isDense: true,
              hintText: '–',
              semanticCounterText: label,
              filled: true,
              fillColor: surface2,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
            ),
          )),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.s, p = widget.prev;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.fromLTRB(6, 5, 0, 5),
      decoration: BoxDecoration(
          color: widget.current ? palette.selected : null,
          borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        SizedBox(
            width: 32,
            child: Text(s.drop ? 'D' : '${widget.n + 1}',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700))),
        Expanded(
            flex: 6,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                    p == null
                        ? '–'
                        : widget.ex.kind == Kind.vekt
                            ? '${kgFmt(p.kg ?? 0)} × ${p.reps}'
                            : setFmt(widget.ex, p),
                    style: mutedText.copyWith(fontFeatures: tabular)))),
        if (widget.ex.kind == Kind.vekt)
          _field(kg, 'Kilo', true, (v) => s.kg = _parse(v)),
        _field(reps, widget.ex.unit, false, (v) => s.reps = int.tryParse(v)),
        SizedBox(
          width: 52,
          child: IconButton(
            tooltip: s.done ? 'Angre sett ${widget.n + 1}' : 'Fullfør sett ${widget.n + 1}',
            iconSize: 36,
            onPressed: _toggle,
            icon: Icon(
                s.done ? Icons.check_circle : Icons.radio_button_unchecked,
                color: s.done ? good : muted),
          ),
        ),
      ]),
    );
  }
}
