import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'glass.dart';
import 'health.dart' show minutesFmt;
import 'interval.dart';
import 'trip.dart';
import 'trip_map.dart';
import 'ui.dart';

void openTrip(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(
        settings: const RouteSettings(name: 'tur'),
        builder: (_) => const TripPage()));

/// Veien inn til turene.
class TripStartCard extends StatelessWidget {
  const TripStartCard({super.key});
  @override
  Widget build(BuildContext context) => Tile(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: const IconTile(CupertinoIcons.map_fill, Area.food),
          title: const Text('Ut på tur',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          subtitle: Text('Gå, jogg eller fjelltur, med kart', style: mutedText),
          trailing:
              Icon(CupertinoIcons.chevron_forward, size: 18, color: muted),
          onTap: () => openTrip(context),
        ),
      );
}

/// Vises når en tur tas opp, så man finner tilbake til den.
class TripCard extends StatelessWidget {
  const TripCard({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: trips,
        builder: (context, _) => !trips.running
            ? const SizedBox()
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Tile(
                  color: accent,
                  child: ListTile(
                    onTap: () => openTrip(context),
                    textColor: onAccent,
                    iconColor: onAccent,
                    leading: Icon(trips.kind!.icon, size: 30),
                    title: Text(
                        trips.paused
                            ? '${trips.kind!.label}, pause'
                            : trips.kind!.label,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${kmFmt(trips.meters)}, ${clockFmt(trips.seconds())}',
                        style: const TextStyle(fontFeatures: tabular)),
                    trailing: const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
      );
}

class TripPage extends StatefulWidget {
  const TripPage({super.key});
  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  @override
  void dispose() {
    if (!trips.running) trips.saved = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([trips, intervals]),
      builder: (context, _) => Scaffold(
          appBar: AppBar(
              title: Text(trips.kind?.label ??
                  trips.saved?.name ??
                  'Ut på tur')),
          body: SafeArea(
              child: trips.running
                  ? const _Live()
                  : trips.saved != null
                      ? _Done(trips.saved!)
                      : const _Setup())));
}

class _Setup extends StatefulWidget {
  const _Setup();
  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late TripKind kind = store.history.reversed
          .map((w) => w.trip?.kind)
          .nonNulls
          .firstOrNull ??
      TripKind.walk;
  bool clock = false, busy = false;

  Future<void> _start() async {
    setState(() => busy = true);
    final state = await trips.allowed();
    if (!mounted) return;
    if (state == 'ok') {
      try {
        await trips.start(kind, clock: clock && !intervals.running);
      } catch (e) {
        debugPrint('Tur: $e');
        if (mounted) toast(context, 'Fikk ikke startet turen. Prøv igjen.');
      }
    } else {
      final off = state == 'off';
      if (await confirm(
          context,
          off ? 'Posisjon er slått av' : 'Appen må få bruke posisjonen',
          off
              ? 'Slå på posisjon på telefonen, så turen kan tegnes på kartet.'
              : 'Velg «Når appen er i bruk» og «Nøyaktig». Posisjonen brukes bare mens du tar opp en tur.',
          state == 'denied' ? 'Prøv igjen' : 'Åpne innstillinger')) {
        if (state != 'denied') {
          native('locationSettings');
        } else if (mounted) {
          return _start();
        }
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              for (final k in TripKind.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Semantics(
                    button: true,
                    selected: k == kind,
                    child: Tile(
                      selected: k == kind,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        leading: IconTile(k.icon, Area.food),
                        title: Text(k.label,
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w700)),
                        subtitle: Text(k.about, style: mutedText),
                        trailing: k == kind
                            ? Icon(CupertinoIcons.checkmark_circle_fill,
                                size: 28, color: accent)
                            : null,
                        onTap: () => setState(() => kind = k),
                      ),
                    ),
                  ),
                ),
              if (!intervals.running) ...[
                const Heading('Intervaller'),
                WheelField<String>(
                    label: 'Klokke',
                    options: {
                      '': 'Ingen',
                      for (final k in IntervalSpec.presets.keys) k: k,
                      if (intervals.spec.preset == null)
                        'Eget': intervals.spec.name,
                    },
                    value: clock ? intervals.spec.preset ?? 'Eget' : '',
                    onChanged: (k) => setState(() {
                          clock = k != '';
                          if (IntervalSpec.presets[k] case final p?) {
                            intervals.setup(p);
                          }
                        })),
                const SizedBox(height: 10),
                Text(
                    clock
                        ? '${intervals.spec.rounds} drag på ${secondsFmt(intervals.spec.work)}. Du får lyd ved hvert bytte.'
                        : 'Raske deler får sin egen farge på kartet, også uten klokke.',
                    style: mutedText),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 62)),
                onPressed: busy ? null : _start,
                child: Text('Start ${kind.label.toLowerCase()}',
                    style: const TextStyle(fontSize: 20))),
          ),
        ),
      ]);
}

/// Ett stort tall med navnet rett under.
class _Number extends StatelessWidget {
  final String value, label;
  const _Number(this.value, this.label);
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(children: [
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 34,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.6,
                      fontFeatures: tabular))),
          Text(label, textAlign: TextAlign.center, style: mutedText),
        ]),
      );
}

class _Live extends StatelessWidget {
  const _Live();

  Future<void> _stop(BuildContext context) async {
    // Uten bevegelse er det ikke noe å vise på kartet.
    if (trips.points.length < 2) {
      if (await confirm(context, 'Avslutte turen?',
          'GPS-en har ikke registrert noen strekning, så ingenting blir lagret.',
          'Avslutt', destructive: true)) {
        await trips.stop(save: false);
      }
      return;
    }
    final save = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Avslutte turen?'),
              content: Text(
                  '${kmFmt(trips.meters)} på ${clockFmt(trips.seconds())}.',
                  style: const TextStyle(fontSize: 18)),
              actionsOverflowButtonSpacing: 8,
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Fortsett')),
                TextButton(
                    style: TextButton.styleFrom(foregroundColor: danger),
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Forkast')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Lagre')),
              ],
            ));
    if (save != null) await trips.stop(save: save);
  }

  // Lytter selv, for en const-widget tegnes ikke på nytt av siden rundt.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([trips, intervals]),
      builder: (context, _) =>
          trips.running ? _page(context) : const SizedBox());

  Widget _page(BuildContext context) {
    final fast = fastParts(trips.points);
    final p = intervals.running && intervals.inTrip ? intervals.position() : null;
    return LayoutBuilder(
      builder: (context, c) => Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(
                child: TripMap(trips.points,
                    fast: fast, near: trips.last, follow: true)),
            if (trips.paused || !trips.found)
              Positioned(
                left: 12,
                top: 12,
                right: 76,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    color: surface,
                    elevation: 5,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Text(
                          trips.paused
                              ? 'Pause'
                              : 'Leter etter GPS. Det går raskest ute.',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: c.maxHeight * .62),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(children: [
              if (p case (final i, final ms)) ...[
                _Leg(intervals.spec.legs[i], (ms / 1000).ceil()),
                const SizedBox(height: 14),
              ],
              Row(children: [
                Expanded(child: _Number(kmFmt(trips.meters), 'Lengde')),
                const SizedBox(width: 14),
                Expanded(child: _Number(clockFmt(trips.seconds()), 'Tid')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: _Number(
                        speedFmt(trips.kind!, trips.speedNow), 'Fart nå')),
                const SizedBox(width: 14),
                Expanded(
                    child: trips.kind == TripKind.hike
                        ? _Number('${climbOf(trips.points).round()} m',
                            'Høydemeter opp')
                        : _Number(
                            speedFmt(
                                trips.kind!,
                                trips.seconds() == 0
                                    ? 0
                                    : trips.meters / trips.seconds()),
                            'Snitt')),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 60)),
                      onPressed: trips.paused ? trips.resume : trips.pause,
                      icon: Icon(trips.paused
                          ? CupertinoIcons.play_fill
                          : CupertinoIcons.pause_fill),
                      label: FittedBox(
                          child: Text(trips.paused ? 'Fortsett' : 'Pause'))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: danger,
                          side: BorderSide(color: danger, width: 2),
                          minimumSize: const Size(0, 60)),
                      onPressed: () => _stop(context),
                      child: const FittedBox(
                          child: Text('Avslutt',
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700)))),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Delen av intervallene som er i gang.
class _Leg extends StatelessWidget {
  final Leg leg;
  final int left;
  const _Leg(this.leg, this.left);
  @override
  Widget build(BuildContext context) {
    final work = leg.phase == Phase.work, front = work ? onAccent : ink;
    return Tile(
      color: work ? accent : surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(children: [
          Expanded(
            child: Text(
                work
                    ? 'Drag ${leg.round} av ${intervals.spec.rounds}'
                    : leg.phase.label,
                style: TextStyle(
                    color: front, fontSize: 21, fontWeight: FontWeight.w700)),
          ),
          Text(mmss(left),
              style: TextStyle(
                  color: front,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabular)),
        ]),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  final Workout w;
  const _Done(this.w);
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const Text('Bra jobba!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TripView(w),
          const SizedBox(height: 18),
          Text('Turen ligger i historikken.',
              textAlign: TextAlign.center, style: mutedText),
          const SizedBox(height: 14),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 58)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Ferdig')),
        ],
      );
}

/// Kart og tall for en lagret tur.
class TripView extends StatelessWidget {
  final Workout w;
  const TripView(this.w, {super.key});

  @override
  Widget build(BuildContext context) {
    final trip = w.trip!;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: MergeSemantics(
            child: Wrap(
                spacing: 14,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(label, style: mutedText.copyWith(fontSize: 17)),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          fontFeatures: tabular)),
                ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (trip.points.length > 1) ...[
        Tile(
          child: SizedBox(
            height: 340,
            child: Stack(children: [
              Positioned.fill(
                  child:
                      TripMap(trip.points, fast: trip.fast, still: true)),
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: 'Åpne kartet',
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => Scaffold(
                                    appBar: AppBar(title: Text(w.name)),
                                    body: TripMap(trip.points,
                                        fast: trip.fast))))),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: 12,
                child: IgnorePointer(
                  child: Material(
                    color: surface,
                    elevation: 5,
                    shape: const CircleBorder(),
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                            CupertinoIcons.arrow_up_left_arrow_down_right,
                            size: 24,
                            color: ink)),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        if (trip.fast.isNotEmpty) ...[
          const TripLegend(),
          const SizedBox(height: 14),
        ],
      ],
      Group(children: [
        row('Lengde', kmFmt(trip.meters)),
        row('Tid', clockFmt(trip.seconds)),
        row('Snittfart', speedFmt(trip.kind, trip.speed)),
        if (trip.climb >= 5) row('Høydemeter opp', '${trip.climb.round()} m'),
        if (w.intervals case (final n, final s))
          row('Intervaller', '$n drag på ${secondsFmt(s)}'),
      ]),
      if (trip.fast.isNotEmpty) ...[
        const Heading('Raske deler'),
        for (final (i, f) in trip.fast.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tile(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: MergeSemantics(
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                          color: fastLine, shape: BoxShape.circle),
                      child: Text('${i + 1}',
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(speedFmt(trip.kind, f.speed),
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: tabular)),
                            Text('${kmFmt(f.meters)} på ${secondsFmt(f.seconds)}',
                                style: mutedText),
                          ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ],
    ]);
  }
}

/// Kort om turen, til lista i historikken.
String tripSummary(Trip t) =>
    '${kmFmt(t.meters)}, ${minutesFmt(t.seconds / 60)}, ${speedFmt(t.kind, t.speed)}';
