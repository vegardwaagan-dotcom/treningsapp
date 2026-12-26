import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'fasting.dart';
import 'garmin.dart';
import 'glass.dart';
import 'progress.dart';
import 'ui.dart';

/// Det vekten måler. [step] er minste trinn på aksen i grafen.
enum Metric {
  weight('Vekt', 'kg', 1),
  fat('Fettprosent', '%', 1),
  muscle('Muskelmasse', 'kg', 1),
  water('Kroppsvann', '%', 1),
  bone('Beinmasse', 'kg', .1),
  bmi('BMI', '', 1),
  visceral('Visceralt fett', '', 1),
  physique('Kroppstype', 'av 9', 1),
  age('Metabolsk alder', 'år', 1);

  final String label, unit;
  final double step;
  const Metric(this.label, this.unit, this.step);

  double? of(Body b) => switch (this) {
        weight => b.weight,
        fat => b.fat,
        muscle => b.muscle,
        water => b.water,
        bone => b.bone,
        bmi => b.bmi,
        visceral => b.visceral,
        physique => b.physique,
        age => b.age,
      };

  String fmt(double v) => '${num1(v)} $unit'.trim();
}

const _periods = {
  30: '1 måned',
  90: '3 måneder',
  365: '1 år',
  0: 'Alt'
};

class BodyPage extends StatefulWidget {
  /// Viser målingene uten kobling til Garmin, for tester.
  final bool preview;
  const BodyPage({super.key, this.preview = false});
  @override
  State<BodyPage> createState() => _BodyPageState();
}

class _BodyPageState extends State<BodyPage> {
  Metric metric = Metric.weight;
  int days = 90;

  /// År og måneder brukeren har åpnet eller lukket selv.
  final toggled = <(int, int)>{};

  @override
  void initState() {
    super.initState();
    final last = garmin.lastSync;
    if (last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 15)) {
      // Etter første bygging, siden sync gir beskjed til lytterne.
      WidgetsBinding.instance.addPostFrameCallback((_) => garmin.sync());
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: garmin,
      builder: (context, _) =>
          garmin.connected || widget.preview ? _data(context) : const _Connect());

  Widget _data(BuildContext context) {
    final all = garmin.list, now = DateTime.now();
    final last = all.lastOrNull;
    final metrics = [
      for (final m in Metric.values)
        if (all.any((b) => m.of(b) != null)) m
    ];
    final m = metrics.contains(metric) ? metric : Metric.weight;
    final from = DateTime(now.year, now.month, now.day - days);
    final points = [
      for (final b in all)
        if (days == 0 || !b.time.isBefore(from))
          if (m.of(b) case final v?) (b.time, v)
    ];
    final rows = _rows(all);
    return RefreshIndicator(
      onRefresh: garmin.sync,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.list(children: [
              Heading('Vekt',
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (garmin.syncing)
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    else
                      IconButton(
                          tooltip: 'Hent nye målinger',
                          icon: const Icon(Icons.sync),
                          onPressed: garmin.sync),
                    MenuButton(tooltip: 'Valg for Garmin', items: [
                      MenuChoice(
                          'Hent alt på nytt',
                          CupertinoIcons.arrow_2_circlepath,
                          () => garmin.sync(all: true)),
                      MenuChoice('Bytt nøkkel', CupertinoIcons.lock,
                          () => _changeKey(context)),
                      MenuChoice('Koble fra Garmin', CupertinoIcons.xmark_circle,
                          () => _disconnect(context),
                          destructive: true),
                    ]),
                  ])),
              if (garmin.error case final e?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(e, style: TextStyle(color: danger)),
                ),
              if (last == null)
                Text(
                    garmin.syncing
                        ? 'Henter målingene dine fra Garmin …'
                        : 'Ingen målinger ennå. Gå på vekten, vent til den har sendt målingen til Garmin Connect, og trykk på oppdater.',
                    style: mutedText)
              else ...[
                Text('Sist målt ${whenFmt(last.time, now)}', style: mutedText),
                const SizedBox(height: 12),
                for (var i = 0; i < metrics.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: IntrinsicHeight(
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _tile(metrics[i], m, all)),
                            const SizedBox(width: 10),
                            Expanded(
                                child: i + 1 < metrics.length
                                    ? _tile(metrics[i + 1], m, all)
                                    : const SizedBox()),
                          ]),
                    ),
                  ),
                Heading(m.label),
                WheelField(
                    label: 'Periode',
                    options: _periods,
                    value: days,
                    onChanged: (v) => setState(() => days = v)),
                const SizedBox(height: 16),
                if (points.length > 1) ...[
                  Text(_change(m, points), style: mutedText),
                  const SizedBox(height: 8),
                  Chart(
                      key: ValueKey((m, days, points.length)),
                      points: points,
                      unit: m.unit,
                      minStep: m.step),
                ] else
                  Text(
                      'Grafen trenger minst to målinger i perioden. Velg en lengre periode.',
                      style: mutedText),
                Heading('Alle målinger (${all.length})'),
              ],
            ]),
          ),
          SliverList.builder(
              itemCount: rows.length, itemBuilder: (_, i) => rows[i]),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 32 + bottomInset(context)),
              child: Text(
                  'Fra Garmin Connect. Fett, muskler, vann og bein er anslag som svinger med væske og tidspunkt. Se på utviklingen over tid, og vei deg til samme tid på dagen.',
                  style: TextStyle(color: muted, fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }

  /// Målingene under år og måned, nyeste først. Siste år og måned er åpne.
  List<Widget> _rows(List<Body> all) {
    final years = <int, Map<int, List<Body>>>{};
    for (final b in all.reversed) {
      ((years[b.time.year] ??= {})[b.time.month] ??= []).add(b);
    }
    Widget group((int, int) key, bool first, String text, List<Body> list) {
      final open = first != toggled.contains(key), year = key.$2 == 0;
      final mean = list.fold(0.0, (a, b) => a + b.weight) / list.length;
      return Semantics(
        expanded: open,
        child: ListTile(
          contentPadding: EdgeInsets.only(left: year ? 16 : 28, right: 16),
          title: Text(text,
              style: TextStyle(
                  fontSize: year ? 20 : 16,
                  fontWeight: year ? FontWeight.w700 : FontWeight.w600)),
          subtitle: Text(
              '${list.length == 1 ? '1 måling' : '${list.length} målinger'}, snitt ${Metric.weight.fmt(mean)}',
              style: mutedText),
          trailing: AnimatedRotation(
              turns: open ? .25 : 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(CupertinoIcons.chevron_forward,
                  size: 18, color: muted)),
          onTap: () => setState(() =>
              toggled.contains(key) ? toggled.remove(key) : toggled.add(key)),
        ),
      );
    }

    bool isOpen((int, int) key, bool first) => first != toggled.contains(key);
    return [
      for (final (i, MapEntry(key: year, value: months))
          in years.entries.indexed) ...[
        group((year, 0), i == 0, '$year',
            [for (final m in months.values) ...m]),
        if (isOpen((year, 0), i == 0))
          for (final (j, MapEntry(key: month, value: list))
              in months.entries.indexed) ...[
            group((year, month), i == 0 && j == 0,
                cap(monthFmt(DateTime(year, month)).split(' ').first), list),
            if (isOpen((year, month), i == 0 && j == 0))
              for (final b in list) _measurement(b),
          ],
      ],
    ];
  }

  Widget _measurement(Body b) => ListTile(
        contentPadding: const EdgeInsets.only(left: 40, right: 16),
        title: Text(cap(dayFmt(b.time))),
        subtitle: Text(
            [
              for (final x in Metric.values.skip(1))
                if (x.of(b) case final v?)
                  '${x == Metric.bmi ? x.label : x.label.toLowerCase()} ${x.fmt(v)}'
            ].join(', '),
            style: mutedText),
        trailing: Text(Metric.weight.fmt(b.weight),
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontFeatures: tabular)),
      );

  String _change(Metric m, List<(DateTime, double)> p) {
    final d = p.last.$2 - p.first.$2;
    if (d.abs() < .05) return 'Uendret i perioden';
    return '${d > 0 ? '+' : '−'}${m.fmt(d.abs())} i perioden';
  }

  Widget _tile(Metric x, Metric selected, List<Body> all) {
    final last = all.lastWhere((b) => x.of(b) != null);
    return Semantics(
      button: true,
      selected: x == selected,
      child: Card(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: x == selected
                ? BorderSide(color: accent, width: 2)
                : BorderSide.none),
        child: InkWell(
          onTap: () => setState(() => metric = x),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.label, style: mutedText),
              const SizedBox(height: 4),
              Text(x.fmt(x.of(last)!),
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabular)),
            ]),
          ),
        ),
      ),
    );
  }

  void _changeKey(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (c) => Scaffold(
              appBar: AppBar(title: const Text('Bytt nøkkel')),
              body: _Connect(onDone: () => Navigator.pop(c)))));

  Future<void> _disconnect(BuildContext context) async {
    if (await confirm(
        context,
        'Koble fra Garmin?',
        'Nøkkelen og målingene slettes fra telefonen. Alt ligger fortsatt i Garmin Connect.',
        'Koble fra',
        destructive: true)) {
      await garmin.disconnect();
    }
  }
}

class _Connect extends StatefulWidget {
  final VoidCallback? onDone;
  const _Connect({this.onDone});
  @override
  State<_Connect> createState() => _ConnectState();
}

class _ConnectState extends State<_Connect> {
  final key = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    key.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final k = key.text.trim();
    // En nøkkel med linjeskift eller mellomrom er limt inn feil.
    if (k.isEmpty || k.contains(RegExp(r'[^\x21-\x7e]'))) {
      setState(() => error = 'Lim inn hele nøkkelen, uten mellomrom.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final e = await garmin.connect(k);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = e;
    });
    if (e == null) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const Heading('Koble til Garmin-vekten'),
          Text(
              'Garmin Index S2 sender målingene til Garmin Connect. Appen henter dem derfra med en personlig nøkkel som du lager selv.',
              style: mutedText),
          const SizedBox(height: 16),
          for (final (i, s) in const [
            'Åpne Garmin Connect med knappen under, og logg inn.',
            'Velg Create Key, godta vilkårene og velg ett år som varighet.',
            'Kopier nøkkelen. Garmin viser den bare én gang.',
            'Gå tilbake hit og lim den inn.',
          ].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 28,
                    child: Text('${i + 1}.',
                        style: const TextStyle(fontWeight: FontWeight.w700))),
                Expanded(child: Text(s)),
              ]),
            ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => openWeb(garminKeyPage),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Åpne Garmin Connect')),
          const SizedBox(height: 20),
          TextField(
            controller: key,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => busy ? null : _go(),
            decoration: InputDecoration(
              labelText: 'Personlig nøkkel',
              border: const OutlineInputBorder(),
              errorText: error,
              errorMaxLines: 4,
              suffixIcon: IconButton(
                tooltip: 'Lim inn',
                icon: const Icon(Icons.content_paste),
                onPressed: () async {
                  final t = await Clipboard.getData(Clipboard.kTextPlain);
                  if (mounted) key.text = t?.text?.trim() ?? '';
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: busy ? null : _go,
              child: Text(busy ? 'Kobler til …' : 'Koble til')),
          const SizedBox(height: 16),
          Text(
              'Nøkkelen gir lesetilgang til helsedataene dine i Garmin. Den lagres bare på denne telefonen, sendes bare til Garmin og er ikke med i sikkerhetskopien. Ikke del den med noen. Du kan slette den i Garmin Connect når som helst.',
              style: mutedText),
        ],
      );
}
