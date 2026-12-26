import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'diary.dart';
import 'diet.dart';
import 'garmin.dart';
import 'glass.dart';
import 'health.dart';
import 'needs.dart';
import 'ui.dart';

void openNeeds(BuildContext context) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => const NeedsPage()));

/// Kalkulator for hvor mye mat kroppen trenger.
class NeedsPage extends StatefulWidget {
  const NeedsPage({super.key});
  @override
  State<NeedsPage> createState() => _NeedsPageState();
}

class _NeedsPageState extends State<NeedsPage> {
  late Needs n = store.needs ??
      Needs(
          height: health.data[HealthKind.height]?.lastOrNull?.value
                  .round()
                  .clamp(140, 215) ??
              175)
          .withDiet(store.diet)
          .copy(carbLimit: store.carbLimit);

  void _set(Needs to) {
    setState(() => n = to);
    // Er målet i bruk, følger dagboka med.
    if (store.needs != null) store.setNeeds(to);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Kalkulator')),
        body: ListenableBuilder(
          listenable: Listenable.merge([store, garmin, health]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [..._input(), ..._result()],
          ),
        ),
      );

  Widget _wheel<T>(String label, Map<T, String> options, T value,
          Needs Function(T) change) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: WheelField<T>(
            label: label,
            options: options,
            value: value,
            onChanged: (v) => _set(change(v))),
      );

  List<Widget> _input() {
    final year = DateTime.now().year, scale = scaleWeight();
    final kilos = {for (var k = 35; k <= 250; k++) k.toDouble(), n.weight}
        .toList()
      ..sort();
    return [
      const Heading('Hva vil du?'),
      _wheel('Mål', {for (final a in Aim.values) a: a.label}, n.aim,
          n.withAim),
      if (n.aim.paces.isNotEmpty)
        _wheel(
            'Tempo',
            {
              for (final p in {...n.aim.paces, n.pace}.toList()..sort())
                p: '${kgFmt((p / 10).round() / 100)} kg i uka'
            },
            n.pace,
            (p) => n.copy(pace: p)),
      if (n.aim.paces.isNotEmpty) EnergyWheel(n, _set),
      const Heading('Diett'),
      DietFields(n.diet, n.carbLimit, (d, limit) {
        // Dietten gjelder også ukemenyen når det ikke er satt noe mål.
        store.setDiet(d, limit);
        _set(n.withDiet(d).copy(carbLimit: limit));
      }),
      const Heading('Om deg'),
      _wheel('Kjønn', const {true: 'Mann', false: 'Kvinne'}, n.male,
          (v) => n.copy(male: v)),
      _wheel('Født', {for (var y = year - 95; y <= year - 18; y++) y: '$y'},
          n.born, (v) => n.copy(born: v)),
      _wheel('Høyde', {for (var h = 140; h <= 215; h++) h: '$h cm'}, n.height,
          (v) => n.copy(height: v)),
      _wheel(
          'Vekt',
          {for (final k in kilos) k: '${num1((k * 10).round() / 10)} kg'},
          n.weight,
          (v) => n.copy(ownWeight: () => v)),
      if (scale != null)
        n.ownWeight == null
            ? Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text('Vekten hentes fra siste måling.',
                    style: mutedText))
            : TextButton(
                onPressed: () => _set(n.copy(ownWeight: () => null)),
                child: const Text('Bruk siste måling fra vekten')),
      _wheel('Aktivitet', {for (final a in Active.values) a: a.label}, n.active,
          (v) => n.copy(active: v)),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('${n.active.about}.', style: mutedText)),
    ];
  }

  List<Widget> _result() {
    final using = store.needs != null, w = n.weekly;
    final speed = w.abs() < .02
        ? 'Da holder du vekten.'
        : 'Da går du ${w < 0 ? 'ned' : 'opp'} omtrent ${kgFmt((w.abs() * 10).round() / 10)} kg i uka.';
    Widget row(String name, String value, [String? detail]) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: MergeSemantics(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(name, style: const TextStyle(fontSize: 17)),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                          fontFeatures: tabular)),
                  if (detail != null) Text(detail, style: mutedText),
                ]),
          ),
        );
    String share(int grams, int per) =>
        '${(grams * per / n.kcal * 100).round()} % av kaloriene';
    return [
      const Heading('Dette trenger du hver dag'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${n.aim.label} · ${n.diet.label}', style: mutedText),
            Text('${thousands(n.kcal.toDouble())} kcal',
                style: TextStyle(
                    color: accent, fontSize: 38, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(speed, style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 4),
            Text(
                'Du forbruker omtrent ${thousands((n.burned / 10).round() * 10)} kcal om dagen.',
                style: mutedText),
            if (n.tooLight || n.limited) ...[
              const SizedBox(height: 10),
              Text(
                  n.tooLight
                      ? 'Du veier alt lite for høyden din. Derfor viser appen det du trenger for å holde vekten. Snakk med legen hvis du vil ned i vekt.'
                      : 'Et underskudd på ${kcalOf(n.pace)} kcal gir for lite mat. Appen går ikke under ${n.male ? 1500 : 1200} kcal, så underskuddet blir ${((n.burned - n.kcal) / 10).round() * 10} kcal.',
                  style: TextStyle(color: danger, fontSize: 16)),
            ],
            if (n.fast) ...[
              const SizedBox(height: 10),
              Text(
                  n.aim == Aim.down
                      ? 'Mer enn 1 kg i uka er raskt. Du kan miste muskler, så snakk med legen først.'
                      : 'Mer enn 1 kg i uka er raskt, og det meste blir fett.',
                  style: const TextStyle(fontSize: 16)),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Group(children: [
        row('Protein', '${n.protein} g', share(n.protein, 4)),
        row('Karbohydrat', '${n.maxCarbs == null ? '' : 'Under '}${n.carbs} g',
            share(n.carbs, 4)),
        row('Fett', '${n.fat} g', share(n.fat, 9)),
        row('Kostfiber', 'Minst ${n.fiber} g'),
        row('Salt', 'Høyst $maxSalt g'),
        row('Drikke', '${num1(n.water)} liter'),
      ]),
      const SizedBox(height: 16),
      if (using) ...[
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(CupertinoIcons.checkmark_circle_fill, color: good),
          const SizedBox(width: 10),
          const Flexible(
              child: Text('Brukes som mål i matdagboka',
                  style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
        ]),
        TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: () => store.setNeeds(null),
            child: const Text('Fjern målet')),
      ] else
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => store.setNeeds(n),
            child: const Text('Bruk som mål i matdagboka')),
      const Heading('Vitaminer og mineraler'),
      Text(
          'Anbefalt hver dag. Appen teller ikke disse i dagboka, men et variert kosthold dekker det meste.',
          style: mutedText),
      const SizedBox(height: 12),
      Group(children: [
        for (final (name, amount, from) in n.vitamins) row(name, amount, from),
      ]),
      const SizedBox(height: 14),
      Text(
          'Kaloriene er et anslag. Vei deg hver uke, og juster hvis vekten ikke går som du vil. '
          'Er du gravid, ammer eller har du en sykdom, må du spørre lege eller ernæringsfysiolog i stedet.\n\n'
          'Kilder: Mifflin-St Jeor for forbruk, og Helsedirektoratet for fiber, salt, vitaminer og mineraler.',
          style: mutedText),
    ];
  }
}

/// Dagens mål i matdagboka, eller veien til kalkulatoren.
class NeedsCard extends StatelessWidget {
  final double kcal;
  final Map<Nutrient, double> eaten;
  const NeedsCard(this.kcal, this.eaten, {super.key});

  @override
  Widget build(BuildContext context) {
    final n = store.needs;
    if (n == null) {
      return Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: const IconTile(CupertinoIcons.plus_slash_minus, Area.food),
          title: const Text('Kalkulator',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          subtitle: Text('Regn ut hvor mye mat du trenger', style: mutedText),
          trailing:
              Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
          onTap: () => openNeeds(context),
        ),
      );
    }
    Widget bar(String name, double have, int goal, String unit, Color color,
        {bool most = false}) {
      final left = goal - have.round();
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: MergeSemantics(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(name, style: const TextStyle(fontSize: 17)),
            Text(
                left > 0
                    ? '${thousands(left.toDouble())} $unit igjen'
                    : left == 0
                        ? (most ? 'Grensen er nådd' : 'Målet er nådd')
                        : '${thousands(-left.toDouble())} $unit over',
                style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    fontFeatures: tabular)),
            const SizedBox(height: 6),
            LinearProgressIndicator(
                value: min(have / goal, 1),
                color: color,
                backgroundColor: surface2,
                minHeight: 10,
                borderRadius: BorderRadius.circular(5)),
            const SizedBox(height: 4),
            Text(
                '${thousands(have)} av ${most ? 'høyst ' : ''}${thousands(goal.toDouble())} $unit',
                style: mutedText.copyWith(fontFeatures: tabular)),
          ]),
        ),
      );
    }

    return Card(
      child: InkWell(
        onTap: () => openNeeds(context),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  child: Text('Mål: ${n.aim.label.toLowerCase()}',
                      style: titleText)),
              Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
            ]),
            bar('Kalorier', kcal, n.kcal, 'kcal', accent),
            // Salt har sitt eget kort lenger nede.
            for (final x in Nutrient.values)
              if (x != Nutrient.salt)
                bar(x.label, eaten[x]!, n.of(x), 'g', x.color,
                    most: x == Nutrient.carbs && n.maxCarbs != null),
          ]),
        ),
      ),
    );
  }
}

/// Hvor mange kalorier under eller over forbruket man vil ligge. Det er det
/// samme valget som tempoet, bare i kalorier.
class EnergyWheel extends StatelessWidget {
  final Needs needs;
  final void Function(Needs) onChanged;
  const EnergyWheel(this.needs, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: WheelField<int>(
            label: needs.aim == Aim.down ? 'Underskudd' : 'Overskudd',
            options: {
              for (final p in {
                for (var k = 100; k <= 2200; k += 50) paceOf(k),
                needs.pace
              }.toList()
                ..sort())
                p: '${kcalOf(p)} kcal'
            },
            value: needs.pace,
            onChanged: (p) => onChanged(needs.copy(pace: p))),
      );
}

/// Dietten som er valgt, og grensen for karbohydrat ved lavkarbo.
class DietFields extends StatelessWidget {
  final DietPlan diet;
  final int limit;
  final void Function(DietPlan, int limit) onChanged;
  const DietFields(this.diet, this.limit, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            title: Text(diet.label,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700)),
            subtitle: Text(diet.about, style: mutedText),
            trailing:
                Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
            onTap: () async {
              final d = await Navigator.push<DietPlan>(context,
                  MaterialPageRoute(builder: (_) => DietPage(diet)));
              if (d != null) onChanged(d, limit);
            },
          ),
        ),
        if (diet == DietPlan.lowCarb) ...[
          const SizedBox(height: 10),
          WheelField<int>(
              label: 'Karbohydrat',
              options: {
                for (final g in {...carbLimits, limit}.toList()..sort())
                  g: 'Under $g g'
              },
              value: limit,
              onChanged: (g) => onChanged(diet, g)),
        ],
        if (diet.note != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(diet.note!, style: const TextStyle(fontSize: 16))),
      ]);
}

/// Alle diettene, med ett kort til hver.
class DietPage extends StatelessWidget {
  final DietPlan now;
  const DietPage(this.now, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Velg diett')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            for (final d in DietPlan.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    selected: d == now,
                    title: Text(d.label,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    subtitle: Text(d.about, style: mutedText),
                    trailing: d == now
                        ? Icon(CupertinoIcons.checkmark, color: accent)
                        : null,
                    onTap: () => Navigator.pop(context, d),
                  ),
                ),
              ),
          ],
        ),
      );
}
