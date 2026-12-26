import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSwitch;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'glass.dart';
import 'plates.dart';
import 'round.dart';
import 'ui.dart';

/// Åpner skivehjelpen for [kg] på øvelsen.
Future<void> showPlates(BuildContext context, Exercise e, double? kg) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _PlateSheet(e, kg));
}

class _PlateSheet extends StatelessWidget {
  final Exercise e;
  final double? kg;
  const _PlateSheet(this.e, this.kg);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final bar = barFor(e), total = kg;
          final on = total == null || bar == 0
              ? null
              : platesFor(total, bar, store.plates);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(total == null ? e.name : '${kgFmt(total)} kg',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
              if (total != null) Text(e.name, style: mutedText),
              const SizedBox(height: 16),
              if (bar == 0)
                Text('Velg hvor mye stanga veier, så ser du skivene.',
                    style: mutedText)
              else if (total == null)
                Text('Fyll inn kilo på settet, så ser du skivene.',
                    style: mutedText)
              else if (on == null)
                Text('Stanga alene veier mer enn dette.', style: mutedText)
              else ...[
                Text('På hver side', style: mutedText),
                Text(on.$1.isEmpty ? 'Ingen skiver' : '${platesText(on.$1)} kg',
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular)),
                const SizedBox(height: 14),
                ExcludeSemantics(child: _BarView(on.$1)),
                if (on.$2 > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                      'Det mangler ${kgFmt(on.$2)} kg på hver side med skivene du har. Dette blir ${kgFmt(total - on.$2 * 2)} kg.',
                      style: TextStyle(color: danger, fontSize: 16)),
                ],
              ],
              const SizedBox(height: 18),
              Card(
                color: surface2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: WheelField(
                      label: 'Stanga veier',
                      inCard: true,
                      options: {
                        for (final b in barWeights)
                          b: b == 0 ? 'Ingen stang' : '${kgFmt(b)} kg'
                      },
                      value: bar,
                      onChanged: (b) {
                        store.bars[e.id] = b;
                        store.save();
                      }),
                ),
              ),
              const Heading('Skiver der du trener'),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final p in allPlates)
                  FilterChip(
                      label: Text('${kgFmt(p)} kg'),
                      selected: store.plates.contains(p),
                      onSelected: (v) {
                        // Minst én skive må være valgt.
                        if (!v && store.plates.length == 1) return;
                        v ? store.plates.add(p) : store.plates.remove(p);
                        store.save();
                      }),
              ]),
            ]),
          );
        },
      );
}

/// Enden av stanga med skivene på, innerst til venstre.
class _BarView extends StatelessWidget {
  final List<double> plates;
  const _BarView(this.plates);

  static final _colors = {
    25.0: Color(0xFFD23B3B),
    20.0: Color(0xFF2B6FD6),
    15.0: Color(0xFFE0B021),
    10.0: Color(0xFF2E9A4B),
  };

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 126,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Container(width: 34, height: 12, color: palette.outline),
            Container(width: 8, height: 40, color: palette.outline),
            for (final p in plates)
              Container(
                width: p >= 10 ? 38 : 34,
                height: 60 + (p.clamp(0, 25) / 25) * 66,
                margin: const EdgeInsets.only(left: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: _colors[p] ?? const Color(0xFF6B6B73),
                    borderRadius: BorderRadius.circular(7)),
                child: Text(kgFmt(p),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        color: p == 15 ? Colors.black : Colors.white,
                        fontSize: p < 2 ? 13 : 16,
                        fontWeight: FontWeight.w700)),
              ),
            Container(width: 60, height: 12, color: palette.outline),
          ]),
        ),
      );
}

/// Lar brukeren skrive eller slette notatet på øvelsen.
Future<void> editNote(BuildContext context, Exercise e) async {
  final text = await showDialog<String>(
      context: context, builder: (_) => _NoteDialog(e));
  if (text != null) store.setNote(e.id, text);
}

class _NoteDialog extends StatefulWidget {
  final Exercise e;
  const _NoteDialog(this.e);
  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final c = TextEditingController(text: store.notes[widget.e.id]);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Notat: ${widget.e.name}'),
        scrollable: true,
        content: TextField(
            controller: c,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                hintText: 'For eksempel: sete i hull 4',
                border: OutlineInputBorder())),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Avbryt')),
          TextButton(
              onPressed: () => Navigator.pop(context, c.text),
              child: const Text('Lagre')),
        ],
      );
}

/// Forslag om lettere vekt etter en RYP-økt der noen reps manglet.
Future<void> offerEase(BuildContext context, Workout done) async {
  final p = store.plan;
  if (!done.plan || p == null) return;
  final all = {
    for (final e in done.exs) e.exId: ?p.ease(e),
  };
  if (all.isEmpty) return;
  final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _EaseSheet(all));
  for (final id in picked ?? const <String>{}) {
    store.ease(id, all[id]!.$2);
  }
}

class _EaseSheet extends StatefulWidget {
  final Map<String, (double, double)> all;
  const _EaseSheet(this.all);
  @override
  State<_EaseSheet> createState() => _EaseSheetState();
}

class _EaseSheetState extends State<_EaseSheet> {
  late final on = widget.all.keys.toSet();
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Litt tungt i dag?',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
              'Du manglet noen reps. Med disse vektene i neste økt bør du klare alle settene. Resten av runden øker derfra.',
              style: mutedText),
          const SizedBox(height: 16),
          for (final MapEntry(key: id, value: (planned, kg))
              in widget.all.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                color: surface2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: MergeSemantics(
                    child: Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(store.ex(id).name,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600)),
                              Text('${kgFmt(kg)} kg',
                                  style: TextStyle(
                                      color: accent,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: tabular)),
                              Text('i stedet for ${kgFmt(planned)} kg',
                                  style: mutedText),
                            ]),
                      ),
                      CupertinoSwitch(
                          value: on.contains(id),
                          activeTrackColor: good,
                          onChanged: (v) => setState(
                              () => v ? on.add(id) : on.remove(id))),
                    ]),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          FilledButton(
              onPressed: () => Navigator.pop(context, on),
              child: Text(on.isEmpty ? 'Behold planen' : 'Bruk lettere vekt')),
        ]),
      );
}

void openRound(BuildContext context, Round r) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => RoundPage(r)));

/// Oppsummering av en fullført runde med RYP.
class RoundPage extends StatelessWidget {
  final Round r;
  const RoundPage(this.r, {super.key});

  Widget _number(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
        child: MergeSemantics(
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 18))),
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    fontFeatures: tabular)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final up = [for (final g in r.gains) ?g.percent];
    final mean = up.isEmpty ? null : up.reduce((a, b) => a + b) / up.length;
    return Scaffold(
      appBar: AppBar(title: Text('Runde ${r.round}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(r.title,
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          Text('Fullført ${dayFmt(r.ended)} ${r.ended.year}', style: mutedText),
          if (mean != null && mean >= .5) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('+${mean.round()} %',
                          style: TextStyle(
                              color: good,
                              fontSize: 40,
                              fontWeight: FontWeight.w800)),
                      Text('sterkere enn i starttesten, i snitt per øvelse',
                          style: mutedText),
                    ]),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Group(children: [
            _number('Økter', '${r.sessions}'),
            _number('Sett', '${r.sets}'),
            _number(
                'Løftet',
                r.volume >= 10000
                    ? '${thousands(r.volume / 1000)} tonn'
                    : '${thousands(r.volume)} kg'),
          ]),
          Heading('Vekt på ${r.testReps} reps'),
          if (r.gains.isEmpty)
            Text('Ingen øvelser med vekt er ført i denne runden.',
                style: mutedText),
          for (final g in r.gains)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(store.ex(g.exId).name,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                            g.from == null
                                ? '${num1(g.to)} kg'
                                : '${kgFmt(g.from!)} → ${num1(g.to)} kg',
                            style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                fontFeatures: tabular)),
                        if (g.percent case final v?)
                          Text(
                              v.abs() < .5
                                  ? 'Som i starttesten'
                                  : '${v > 0 ? '+' : '−'}${v.abs().round()} %',
                              style: TextStyle(
                                  color: v >= .5 ? good : muted,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600)),
                      ]),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
              'Den siste vekten er regnet ut fra det beste settet ditt i runden. Det er et anslag, så en ny starttest er mer nøyaktig.',
              style: mutedText),
        ],
      ),
    );
  }
}
