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
    // Etter første bygging, siden sync gir beskjed til lytterne.
    WidgetsBinding.instance.addPostFrameCallback((_) => garmin.refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: garmin,
      builder: (context, _) =>
          garmin.connected || widget.preview
              ? _data(context)
              : const Column(children: [
                  Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: PageTitle('Vekt')),
                  Expanded(child: _Connect()),
                ]));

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
              PageTitle('Vekt',
                  over: last == null
                      ? null
                      : 'Sist målt ${whenFmt(last.time, now)}',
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
                _hero(m, points, all),
                const SizedBox(height: 12),
                for (var i = 0; i < metrics.length; i += 3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: IntrinsicHeight(
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var k = i; k < i + 3; k++) ...[
                              if (k > i) const SizedBox(width: 8),
                              Expanded(
                                  child: k < metrics.length
                                      ? _tile(metrics[k], m, all)
                                      : const SizedBox()),
                            ],
                          ]),
                    ),
                  ),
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
    bool isOpen((int, int) key, bool first) => first != toggled.contains(key);
    void toggle((int, int) key) => setState(() =>
        toggled.contains(key) ? toggled.remove(key) : toggled.add(key));
    String summary(List<Body> list) {
      final mean = list.fold(0.0, (a, b) => a + b.weight) / list.length;
      return '${list.length == 1 ? '1 måling' : '${list.length} målinger'}, snitt ${Metric.weight.fmt(mean)}';
    }

    Widget arrow(bool open) => AnimatedRotation(
        turns: open ? .25 : 0,
        duration: const Duration(milliseconds: 200),
        child: Icon(CupertinoIcons.chevron_forward, size: 18, color: muted));

    final out = <Widget>[];
    for (final (i, MapEntry(key: year, value: months))
        in years.entries.indexed) {
      final yearOpen = isOpen((year, 0), i == 0);
      out.add(Semantics(
        expanded: yearOpen,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          title: Text('$year',
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3)),
          subtitle:
              Text(summary([for (final m in months.values) ...m]), style: mutedText),
          trailing: arrow(yearOpen),
          onTap: () => toggle((year, 0)),
        ),
      ));
      if (!yearOpen) continue;
      // Månedene i et år ligger i én avrundet flate.
      final block = <Widget>[];
      for (final (j, MapEntry(key: month, value: list))
          in months.entries.indexed) {
        final first = i == 0 && j == 0, open = isOpen((year, month), first);
        block.add(Semantics(
          expanded: open,
          child: ListTile(
            title: Text(cap(monthFmt(DateTime(year, month)).split(' ').first),
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),
            subtitle: Text(summary(list), style: mutedText),
            trailing: arrow(open),
            onTap: () => toggle((year, month)),
          ),
        ));
        if (open) block.addAll(list.map(_measurement));
      }
      for (final (n, row) in block.indexed) {
        final first = n == 0, last = n == block.length - 1;
        final r = Radius.circular(palette.glass ? 26 : 16);
        out.add(Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, last ? 12 : 0),
          child: Material(
            color: surface,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.vertical(
                top: first ? r : Radius.zero, bottom: last ? r : Radius.zero),
            child: Column(children: [
              if (!first) const Divider(height: 1, indent: 16),
              row,
            ]),
          ),
        ));
      }
    }
    return out;
  }

  /// Vekt, fett og muskler i lista. Trykk viser resten.
  Widget _measurement(Body b) => ListTile(
        contentPadding: const EdgeInsets.only(left: 28, right: 16),
        title: Text(cap(dayFmt(b.time)), style: const TextStyle(fontSize: 15)),
        subtitle: b.fat == null && b.muscle == null
            ? null
            : Text(
                [
                  if (b.fat case final v?) 'Fett ${Metric.fat.fmt(v)}',
                  if (b.muscle case final v?) 'muskler ${Metric.muscle.fmt(v)}',
                ].join(', '),
                style: mutedText),
        trailing: Text(Metric.weight.fmt(b.weight),
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontFeatures: tabular)),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: surface,
          builder: (_) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cap(whenFmt(b.time, DateTime.now())),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final x in Metric.values)
                if (x.of(b) case final v?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(children: [
                      Expanded(
                          child: Text(x.label,
                              style: const TextStyle(fontSize: 16))),
                      Text(x.fmt(v),
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFeatures: tabular)),
                    ]),
                  ),
            ]),
          ),
        ),
      );

  /// Den valgte målingen, stort, med graf og periode.
  Widget _hero(Metric m, List<(DateTime, double)> points, List<Body> all) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.label, style: mutedText),
            Text(m.fmt(m.of(all.lastWhere((b) => m.of(b) != null))!),
                style: const TextStyle(
                    fontSize: 44,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.2,
                    fontFeatures: tabular)),
            if (points.length > 1) ...[
              Text(_change(m, points), style: mutedText),
              const SizedBox(height: 16),
              Chart(
                  key: ValueKey((m, days, points.length)),
                  points: points,
                  unit: m.unit,
                  minStep: m.step),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    'Grafen trenger minst to målinger i perioden. Velg en lengre periode.',
                    style: mutedText),
              ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            WheelField(
                label: 'Periode',
                inCard: true,
                options: _periods,
                value: days,
                onChanged: (v) => setState(() => days = v)),
          ]),
        ),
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: muted, fontSize: 12, letterSpacing: -.1)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(x.fmt(x.of(last)!),
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular)),
              ),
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
