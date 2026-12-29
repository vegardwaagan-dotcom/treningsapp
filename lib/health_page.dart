import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoSwitch;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'fasting.dart';
import 'glass.dart';
import 'health.dart';
import 'progress.dart';
import 'ui.dart';

void _push(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

void openHealthSetup(BuildContext context) =>
    _push(context, const HealthSetupPage());

/// Treningen er nullstilt, så ingen økter betyr 0 og ikke at data mangler.
bool _reset(HealthKind k) =>
    k == HealthKind.exercise && health.exerciseReset != null;

/// Siste verdi for en funksjon. Trykk åpner graf og historikk.
class HealthTile extends StatelessWidget {
  final HealthKind kind;
  const HealthTile(this.kind, {super.key});

  (String, String) _text(DateTime now) {
    if (!health.canRead.contains(kind) && health.lastRead != null) {
      return ('–', 'Mangler tilgang');
    }
    final list = health.data[kind];
    if (list == null) return ('–', health.loading ? 'Henter …' : 'Ingen data');
    if (list.isEmpty && _reset(kind)) return ('0 økter', 'denne uka');
    if (list.isEmpty) return ('–', 'Ingen data siste 30 dager');
    final last = list.last, day = dayOf(now);
    switch (kind) {
      case HealthKind.exercise:
        final monday = weekStart(now);
        final n = list.where((r) => !r.time.isBefore(monday)).length;
        return (
          n == 1 ? '1 økt' : '$n økter',
          'denne uka. Sist: ${last.title ?? 'Trening'}'
        );
      case HealthKind.sleep:
        final (d, v) = perDay(kind, list).last;
        final deep = last.at(1) ?? 0;
        return (
          kind.fmt(v),
          d == day
              ? deep > 0
                  ? 'i natt, ${hoursFmt(deep)} dyp'
                  : 'i natt'
              : shortDate(d)
        );
      case HealthKind.heart:
        return (
          kind.fmt(last.value),
          '${last.at(1)?.round()}–${last.at(2)?.round()}, ${dayOf(last.time) == day ? 'i dag' : shortDate(last.time)}'
        );
      case HealthKind.pressure:
        return (_pressure(last), whenFmt(last.time, now));
      case HealthKind.cycle:
        return (kind.fmt(last.value), 'fra ${shortDate(last.time)}');
      default:
        if (kind.sum == Sum.total) {
          final today = list.where((r) => dayOf(r.time) == day).firstOrNull;
          final before = [
            for (final r in list)
              if (dayOf(r.time).isBefore(day)) r.value
          ];
          return (
            kind.fmt(today?.value ?? 0),
            before.isEmpty
                ? 'i dag'
                : 'snitt ${kind.fmt(before.reduce((a, b) => a + b) / before.length)}'
          );
        }
        // Fart, kraft og hvilepuls er snitt for dagen, uten klokkeslett.
        return (
          kind.fmt(last.value),
          last.time == dayOf(last.time)
              ? last.time == day
                  ? 'i dag'
                  : shortDate(last.time)
              : whenFmt(last.time, now)
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (value, detail) = _text(DateTime.now());
    return StatTile(
        icon: kind.icon,
        color: kind.color,
        label: kind.label,
        value: value,
        detail: detail,
        arrow: false,
        onTap: () => detail == 'Mangler tilgang'
            ? askHealth(context)
            : _push(context, HealthDetailPage(kind)));
  }
}

String _pressure(Reading r) =>
    '${r.value.round()}/${r.at(1)?.round() ?? '–'} mmHg';

/// Ber om tilgang på nytt. Android viser ikke spørsmålet etter to avslag, og
/// da må tilgangen gis i Health Connect.
Future<void> askHealth(BuildContext context) async {
  await health.ask();
  if (!context.mounted || !health.available || !health.missing) return;
  if (await confirm(
      context,
      'Noe mangler fortsatt tilgang',
      'Du kan gi appen tilgang i Health Connect. Bare det du slår på der, blir hentet eller delt.',
      'Åpne Health Connect')) {
    await health.open();
  }
}

/// Oversikten over funksjonene brukeren har valgt.
class HealthPage extends StatefulWidget {
  const HealthPage({super.key});
  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => health.refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: health,
      builder: (context, _) =>
          health.kinds.isEmpty && health.shares.isEmpty || !health.available
              ? _intro(context)
              : _data(context));

  Widget _intro(BuildContext context) {
    final (text, button) = switch (health.status) {
      'ok' => (
          'Velg selv hva appen skal hente fra Samsung Health: skritt, søvn, puls, trening, blodtrykk og mer. Du kan også sende øktene og maten din den andre veien.',
          'Velg funksjoner'
        ),
      'install' => (
          'Samsung Health deler data med andre apper gjennom Health Connect fra Google. Den må installeres eller oppdateres først.',
          'Hent Health Connect'
        ),
      _ => (
          'Telefonen har ikke Health Connect, som trengs for å hente data fra Samsung Health. Den krever Android 9 eller nyere.',
          null
        ),
    };
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset(context)),
      children: [
        Tile(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Align(
                  alignment: Alignment.centerLeft,
                  child: IconTile(CupertinoIcons.heart_fill, Area.weight)),
              const SizedBox(height: 14),
              const Text('Koble til Samsung Health', style: titleText),
              const SizedBox(height: 8),
              Text(text, style: mutedText),
              if (button != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: () => health.available
                        ? openHealthSetup(context)
                        : health.open(),
                    child: Text(button)),
              ],
              if (health.status == 'install')
                TextButton(
                    onPressed: () async {
                      await health.load();
                      if (context.mounted && health.status == 'install') {
                        toast(context, 'Fant ikke Health Connect ennå.');
                      }
                    },
                    child: const Text('Jeg har installert den')),
            ]),
          ),
        ),
        if (health.status != 'none') ...[
          const SizedBox(height: 12),
          const _Guide(),
        ],
      ],
    );
  }

  Widget _data(BuildContext context) {
    // Funksjoner uten data samles nederst, så de ikke tar plass i oversikten.
    final empty = health.lastRead == null
        ? const <HealthKind>[]
        : [
            for (final k in health.kinds)
              if (!_reset(k) &&
                  health.canRead.contains(k) &&
                  (health.data[k]?.isEmpty ?? false))
                k
          ];
    final kinds = [
      for (final k in health.kinds)
        if (!empty.contains(k)) k
    ];
    final last = health.lastRead ?? health.lastWrite;
    return RefreshIndicator(
      onRefresh: () => health.refresh(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset(context)),
        children: [
          Row(children: [
            Expanded(
                child: Text(
                    health.loading
                        ? 'Henter fra Health …'
                        : last == null
                            ? 'Ikke hentet ennå'
                            : 'Oppdatert ${whenFmt(last, DateTime.now())}',
                    style: mutedText)),
            MenuButton(tooltip: 'Valg for Health', items: [
              MenuChoice('Velg funksjoner', CupertinoIcons.slider_horizontal_3,
                  () => openHealthSetup(context)),
              MenuChoice('Oppdater nå', CupertinoIcons.arrow_2_circlepath,
                  () => health.refresh(force: true)),
              MenuChoice('Åpne Health Connect',
                  CupertinoIcons.arrow_up_right_square, health.open),
            ]),
          ]),
          const SizedBox(height: 8),
          if (health.error case final e?)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(e, style: TextStyle(color: danger))),
          if (health.lastRead != null && health.missing)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Tile(
                child: ListTile(
                  leading:
                      const IconTile(CupertinoIcons.lock_fill, Area.other),
                  title: const Text('Noen valg mangler tilgang'),
                  subtitle: Text('Trykk for å gi tilgang', style: mutedText),
                  trailing: Icon(CupertinoIcons.chevron_forward,
                      size: 16, color: muted),
                  onTap: () => askHealth(context),
                ),
              ),
            ),
          for (var i = 0; i < kinds.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: HealthTile(kinds[i])),
                      const SizedBox(width: 12),
                      Expanded(
                          child: i + 1 < kinds.length
                              ? HealthTile(kinds[i + 1])
                              : const SizedBox()),
                    ]),
              ),
            ),
          if (empty.isNotEmpty) ...[
            if (kinds.isEmpty)
              const _Guide(),
            const Heading('Uten data siste 30 dager'),
            Group(indent: 62, children: [
              for (final k in empty)
                ListTile(
                  leading: IconTile(k.icon, k.color),
                  title: Text(k.label),
                  trailing: Icon(CupertinoIcons.chevron_forward,
                      size: 16, color: muted),
                  onTap: () => _push(context, HealthDetailPage(k)),
                ),
            ]),
          ],
          if (health.shares.isNotEmpty) ...[
            const Heading('Sendes til Health'),
            Group(indent: 62, children: [
              for (final MapEntry(key: s, value: from) in health.shares.entries)
                ListTile(
                  leading: IconTile(s.icon, s.color),
                  title: Text(s.label),
                  subtitle: Text(
                      health.canWrite.contains(s)
                          ? 'Fra og med ${shortDate(from)}'
                          : 'Mangler tilgang',
                      style: mutedText),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Hvordan Samsung Health kobles til Health Connect.
class _Guide extends StatelessWidget {
  const _Guide();
  @override
  Widget build(BuildContext context) => Tile(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Slik får du data fra Samsung Health', style: titleText),
            const SizedBox(height: 8),
            for (final (i, s) in const [
              'Åpne Samsung Health, og gå til Innstillinger.',
              'Trykk på Health Connect, og tillat det du vil dele.',
              'Velg de samme funksjonene her i appen.',
            ].indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 24, child: Text('${i + 1}.')),
                  Expanded(child: Text(s)),
                ]),
              ),
            const SizedBox(height: 8),
            Text(
                'Det kan ta litt tid før de første dataene kommer. Åpne Samsung Health for å hente nytt fra klokka.',
                style: mutedText),
          ]),
        ),
      );
}

/// Valg av hva som hentes og hva som sendes.
class HealthSetupPage extends StatefulWidget {
  const HealthSetupPage({super.key});
  @override
  State<HealthSetupPage> createState() => _HealthSetupPageState();
}

class _HealthSetupPageState extends State<HealthSetupPage> {
  late final read = {...health.kinds};
  late final write = {...health.shares.keys};
  bool busy = false;

  Future<void> _save() async {
    setState(() => busy = true);
    await health.choose(read, write);
    if (!mounted) return;
    if (health.missing) await askHealth(context);
    if (mounted) Navigator.pop(context);
  }

  Widget _row(IconData icon, Color color, String label, String? detail,
          bool on, void Function(bool) change) =>
      MergeSemantics(
        child: ListTile(
          leading: IconTile(icon, color),
          title: Text(label),
          subtitle: detail == null ? null : Text(detail, style: mutedText),
          trailing: CupertinoSwitch(
              value: on,
              activeTrackColor: good,
              onChanged: (v) => setState(() => change(v))),
          onTap: () => setState(() => change(!on)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<HealthKind>>{};
    for (final k in HealthKind.values) {
      (groups[k.group] ??= []).add(k);
    }
    final every = read.length == HealthKind.values.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Velg funksjoner'), actions: [
        TextButton(
            onPressed: () => setState(() => every
                ? read.clear()
                : read.addAll(HealthKind.values)),
            child: Text(every ? 'Velg ingen' : 'Velg alle')),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('Slå på det du vil se i appen. Du kan endre det når som helst.',
              style: mutedText),
          for (final MapEntry(key: name, value: kinds) in groups.entries) ...[
            Heading(name),
            Group(indent: 62, children: [
              for (final k in kinds)
                _row(
                    k.icon,
                    k.color,
                    k.label,
                    k.samsung ? null : 'Deles kanskje ikke av Samsung Health',
                    read.contains(k),
                    (v) => v ? read.add(k) : read.remove(k)),
            ]),
          ],
          const Heading('Sendes til Health'),
          Text(
              'Legges i Health Connect, der Samsung Health og andre apper kan hente det. Gjelder fra i dag. Retter eller sletter du noe her, endres det der også.',
              style: mutedText),
          const SizedBox(height: 10),
          Group(indent: 62, children: [
            for (final s in HealthShare.values)
              _row(s.icon, s.color, s.label, s.detail, write.contains(s),
                  (v) => v ? write.add(s) : write.remove(s)),
          ]),
          const SizedBox(height: 16),
          Text(
              'Helsedataene blir på telefonen. De lagres ikke i appen og er ikke med i sikkerhetskopien.',
              style: mutedText),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
              onPressed: busy ? null : _save,
              child: Text(busy ? 'Kobler til …' : 'Lagre')),
        ),
      ),
    );
  }
}

const _periods = {7: '7 dager', 30: '30 dager', 90: '3 måneder', 365: '1 år'};

/// Graf og historikk for én funksjon.
class HealthDetailPage extends StatefulWidget {
  final HealthKind kind;
  const HealthDetailPage(this.kind, {super.key});
  @override
  State<HealthDetailPage> createState() => _HealthDetailPageState();
}

class _HealthDetailPageState extends State<HealthDetailPage> {
  int days = 30;
  late List<Reading>? list = health.data[widget.kind];
  bool loading = false, failed = false;

  Future<void> _load(int n) async {
    setState(() {
      days = n;
      loading = true;
      failed = false;
    });
    (Map<HealthKind, List<Reading>>, Set<HealthKind>)? r;
    try {
      r = await health.read([widget.kind], n);
    } on Exception catch (e) {
      debugPrint('Health Connect: $e');
    }
    if (!mounted || days != n) return;
    setState(() {
      loading = false;
      final got = r?.$1[widget.kind];
      if (got == null) {
        failed = true;
        list = null;
      } else {
        list = got;
      }
    });
  }

  Future<void> _resetExercise({bool undo = false}) async {
    if (!undo &&
        !await confirm(
            context,
            'Nullstille treningen?',
            'Tellingen starter på 0 økter, og øktene fram til nå skjules her. De blir liggende i Health.',
            'Nullstill',
            destructive: true)) {
      return;
    }
    await health.resetExercise(undo: undo);
    if (mounted) await _load(days);
  }

  @override
  void initState() {
    super.initState();
    if (list == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load(days));
    }
  }

  /// Søyler for summer: per dag, eller snitt per uke eller måned.
  List<(DateTime, double)> _bars(List<(DateTime, double)> perDay) {
    final k = widget.kind, now = dayOf(DateTime.now());
    final from = DateTime(now.year, now.month, now.day - days + 1);
    DateTime slot(DateTime d) => days <= 30
        ? d
        : days <= 90
            ? weekStart(d)
            : DateTime(d.year, d.month);
    final slots = <DateTime, List<double>>{};
    for (var i = 0; i < days; i++) {
      slots[slot(DateTime(from.year, from.month, from.day + i))] ??= [];
    }
    for (final (d, v) in perDay) {
      slots[slot(d)]?.add(v);
    }
    return [
      for (final MapEntry(key: d, value: v) in slots.entries)
        (
          d,
          v.isEmpty
              ? 0
              // Trening vises som sum, resten som snitt av dagene med data.
              : v.reduce((a, b) => a + b) /
                  (k == HealthKind.exercise ? 1 : v.length)
        )
    ];
  }

  String _slotLabel(DateTime d) => days <= 30
      ? shortDate(d)
      : days <= 90
          ? 'Uka fra ${shortDate(d)}'
          : cap(monthFmt(d));

  @override
  Widget build(BuildContext context) {
    final k = widget.kind, data = list ?? const <Reading>[];
    final daily = perDay(k, data);
    return Scaffold(
      appBar: AppBar(title: Text(k.label)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          WheelField(
              label: 'Periode', options: _periods, value: days, onChanged: _load),
          const SizedBox(height: 12),
          if (loading)
            const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()))
          else if (daily.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Empty(
                  k.icon,
                  !failed && _reset(k)
                      ? 'Ingen økter siden du nullstilte.'
                      : failed
                      ? 'Fikk ikke hentet data. Sjekk at appen har tilgang, og prøv igjen.'
                      : k.samsung
                          ? 'Ingen data i denne perioden. Sjekk at Samsung Health deler dette med Health Connect.'
                          : 'Ingen data i denne perioden. Samsung Health deler kanskje ikke dette, men andre apper kan gjøre det.'),
            )
          else ...[
            _summary(k, data, daily),
            // Over lista, så den er lett å finne når det er mange økter.
            if (k == HealthKind.exercise)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton.icon(
                    onPressed: _resetExercise,
                    icon: const Icon(CupertinoIcons.arrow_counterclockwise,
                        size: 18),
                    label: const Text('Nullstill øktene')),
              ),
            Heading(k.sum == Sum.session && k != HealthKind.sleep
                ? 'Alle (${data.length})'
                : 'Dag for dag'),
            Group(children: _rows(context, k, data, daily)),
          ],
          if (_reset(k) && !loading)
            TextButton.icon(
                onPressed: () => _resetExercise(undo: true),
                icon: const Icon(CupertinoIcons.arrow_uturn_left, size: 18),
                label: const Text('Angre nullstilling')),
        ],
      ),
    );
  }

  Widget _summary(HealthKind k, List<Reading> data,
      List<(DateTime, double)> daily) {
    final values = daily.map((d) => d.$2).toList();
    double top(double Function(double, double) pick) => values.reduce(pick);
    final sum = values.reduce((a, b) => a + b);
    final bars = k.sum != Sum.point && k != HealthKind.cycle;
    return Tile(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k == HealthKind.exercise ? 'Totalt' : 'Snitt', style: mutedText),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
                k == HealthKind.exercise
                    ? k.fmt(sum)
                    : k == HealthKind.pressure
                        ? _pressure(Reading(DateTime.now(), [
                            sum / values.length,
                            [for (final r in data) ?r.at(1)].fold(0.0, (a, b) => a + b) /
                                data.length
                          ]))
                        : k.fmt(sum / values.length),
                style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    fontFeatures: tabular)),
          ),
          Text(
              k == HealthKind.exercise
                  ? data.length == 1
                      ? '1 økt'
                      : '${data.length} økter'
                  : 'Lavest ${k.fmt(top((a, b) => a < b ? a : b))}, høyest ${k.fmt(top((a, b) => a > b ? a : b))}',
              style: mutedText),
          if (k != HealthKind.cycle) ...[
            const SizedBox(height: 16),
            Chart(
                key: ValueKey((days, daily.length)),
                points: bars ? _bars(daily) : daily,
                unit: k.unit,
                bars: bars,
                format: k.fmt,
                barLabel: _slotLabel,
                minStep: switch (k) {
                  HealthKind.distance ||
                  HealthKind.water ||
                  HealthKind.glucose ||
                  HealthKind.bone ||
                  HealthKind.temperature =>
                    .1,
                  _ => 1
                }),
            if (k == HealthKind.pressure)
              Text('Grafen viser overtrykket.', style: mutedText),
          ],
        ]),
      ),
    );
  }

  Widget _line(String title, String? detail, String value,
          [VoidCallback? onTap]) =>
      ListTile(
        title: Text(title, style: const TextStyle(fontSize: 17)),
        subtitle: detail == null ? null : Text(detail, style: mutedText),
        trailing: Text(value,
            style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                fontFeatures: tabular)),
        onTap: onTap,
      );

  List<Widget> _rows(BuildContext context, HealthKind k, List<Reading> data,
      List<(DateTime, double)> daily) {
    if (k.sum == Sum.session && k != HealthKind.sleep) {
      return [
        for (final r in data.reversed)
          _line(
              r.title ?? cap(dayFmt(r.time)),
              r.title == null
                  ? null
                  : [cap(dayFmt(r.time)), ?_app(r.source)].join(' · '),
              k.fmt(r.value),
              k == HealthKind.exercise
                  ? () => _session(context, r)
                  : null)
      ];
    }
    final byDay = <DateTime, List<Reading>>{};
    for (final r in data) {
      (byDay[dayFor(k, r)] ??= []).add(r);
    }
    return [
      for (final (d, v) in daily.reversed)
        _line(
            cap(dayFmt(d)),
            _detail(k, byDay[d]!),
            k == HealthKind.pressure
                ? _pressure(byDay[d]!.last)
                : k.fmt(v))
    ];
  }

  String? _detail(HealthKind k, List<Reading> day) {
    double sum(int i) => day.fold(0.0, (a, r) => a + (r.at(i) ?? 0));
    final r = day.first;
    switch (k) {
      case HealthKind.sleep:
        final parts = [
          for (final (i, name) in const [(1, 'dyp'), (3, 'REM'), (2, 'lett')])
            if (sum(i) > 0) '$name ${hoursFmt(sum(i))}'
        ];
        return parts.isEmpty ? null : cap(parts.join(', '));
      case HealthKind.food:
        return [
          for (final (i, name) in const [
            (1, 'protein'),
            (2, 'karbo'),
            (3, 'fett')
          ])
            if (r.at(i) case final v?) '$name ${v.round()} g'
        ].join(', ');
      case HealthKind.heart:
        return 'Lavest ${r.at(1)?.round()}, høyest ${r.at(2)?.round()}';
      case HealthKind.speed || HealthKind.power:
        return r.at(1) == null ? null : 'Høyest ${k.fmt(r.at(1)!)}';
      default:
        return day.length > 1 ? '${day.length} målinger' : null;
    }
  }

  static String? _app(String? package) => switch (package) {
        'com.sec.android.app.shealth' => 'Samsung Health',
        'no.vegard.treningsapp' => 'Treningsappen',
        'com.garmin.android.apps.connectmobile' => 'Garmin Connect',
        'com.google.android.apps.fitness' => 'Google Fit',
        'com.strava' => 'Strava',
        _ => null,
      };

  void _session(BuildContext context, Reading r) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: surface,
        builder: (_) => FutureBuilder(
          future: health.session(r),
          builder: (_, s) {
            final m = s.data ?? const <String, double>{};
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(r.title ?? 'Trening',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    Text(cap(whenFmt(r.time, DateTime.now())), style: mutedText),
                    const SizedBox(height: 12),
                    for (final (label, value) in [
                      ('Varighet', minutesFmt(r.value)),
                      if (m['km'] case final v?)
                        ('Distanse', HealthKind.distance.fmt(v)),
                      if (m['steps'] case final v?) ('Skritt', thousands(v)),
                      if (m['kcal'] case final v?)
                        ('Kalorier', HealthKind.total.fmt(v)),
                      if (m['avg'] case final v?)
                        ('Snittpuls', HealthKind.heart.fmt(v)),
                      if (m['max'] case final v?)
                        ('Makspuls', HealthKind.heart.fmt(v)),
                      if (m['speed'] case final v?)
                        ('Snittfart', HealthKind.speed.fmt(v)),
                      if (m['power'] case final v?)
                        ('Snittkraft', HealthKind.power.fmt(v)),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(children: [
                          Expanded(
                              child: Text(label,
                                  style: const TextStyle(fontSize: 16))),
                          Text(value,
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: tabular)),
                        ]),
                      ),
                  ]),
            );
          },
        ),
      );
}
