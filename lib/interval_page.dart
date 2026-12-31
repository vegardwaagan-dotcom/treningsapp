import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'glass.dart';
import 'health.dart' show minutesFmt;
import 'interval.dart';
import 'trip_page.dart';
import 'ui.dart';

void openIntervals(BuildContext context) {
  // Klokka i en tur vises sammen med kartet.
  if (intervals.running && intervals.inTrip) return openTrip(context);
  Navigator.push(
      context,
      MaterialPageRoute(
          settings: const RouteSettings(name: 'intervall'),
          builder: (_) => const IntervalPage()));
}

String _long(int seconds) =>
    seconds < 60 ? secondsFmt(seconds) : minutesFmt(seconds / 60);

/// Vises når klokka går, så man finner tilbake til den.
class IntervalCard extends StatelessWidget {
  const IntervalCard({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: intervals,
        builder: (context, _) {
          final p = intervals.running && !intervals.inTrip
              ? intervals.position()
              : null;
          if (p == null) return const SizedBox();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Tile(
              color: accent,
              child: ListTile(
                onTap: () => openIntervals(context),
                textColor: onAccent,
                iconColor: onAccent,
                title: Text(intervals.spec.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    '${intervals.paused ? 'Stoppet' : intervals.spec.legs[p.$1].phase.label}, ${mmss((p.$2 / 1000).ceil())} igjen',
                    style: const TextStyle(fontFeatures: tabular)),
                trailing: const Icon(Icons.arrow_forward),
              ),
            ),
          );
        },
      );
}

class IntervalPage extends StatefulWidget {
  const IntervalPage({super.key});
  @override
  State<IntervalPage> createState() => _IntervalPageState();
}

class _IntervalPageState extends State<IntervalPage> {
  @override
  void initState() {
    super.initState();
    native('keepOn', true);
  }

  @override
  void dispose() {
    native('keepOn', false);
    if (!intervals.running) intervals.saved = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: intervals,
      builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Intervaller')),
          body: SafeArea(
              child: intervals.running
                  ? _Clock(intervals.spec, intervals.position(), intervals.paused)
                  : intervals.saved != null
                      ? _Done(intervals.saved!)
                      : _Setup(intervals.spec))));
}

class _Setup extends StatelessWidget {
  final IntervalSpec s;
  const _Setup(this.s);

  static const _seconds = [
    10, 15, 20, 30, 45, 60, 90, 120, 150, 180, 240, 300, 360, 480, 600, //
  ];

  @override
  Widget build(BuildContext context) {
    Widget wheel(String label, Iterable<int> options, int value,
            String Function(int) text, IntervalSpec Function(int) change) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: WheelField(
              label: label,
              options: {for (final o in options) o: text(o)},
              value: value,
              onChanged: (v) => intervals.setup(change(v))),
        );
    String orNone(int v) => v == 0 ? 'Ingen' : secondsFmt(v);
    final about = switch (s.preset) {
      '4 × 4 minutter' =>
        'Hold 85–95 % av makspulsen i dragene, og gå eller jogg rolig i pausene. Du skal bli andpusten, men klare alle fire.',
      '45/15' => 'Korte drag med korte pauser. Hold jevn fart hele veien.',
      'Tabata' =>
        'Åtte korte drag så hardt du klarer. Passer best når du er i god form.',
      _ => null,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        WheelField(
            label: 'Program',
            options: {
              for (final k in IntervalSpec.presets.keys) k: k,
              if (s.preset == null) 'Eget': 'Eget',
            },
            value: s.preset ?? 'Eget',
            onChanged: (k) {
              if (IntervalSpec.presets[k] case final p?) intervals.setup(p);
            }),
        if (about != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
              child: Text(about, style: mutedText)),
        const SizedBox(height: 20),
        wheel('Oppvarming', [for (var m = 0; m <= 20; m++) m * 60], s.warm,
            orNone, (v) => s.copy(warm: v)),
        wheel('Antall drag', [for (var n = 1; n <= 30; n++) n], s.rounds,
            (n) => '$n', (v) => s.copy(rounds: v)),
        wheel('Arbeid', _seconds, s.work, secondsFmt, (v) => s.copy(work: v)),
        wheel('Pause', [0, ..._seconds], s.rest, orNone,
            (v) => s.copy(rest: v)),
        wheel('Rolig ned', [for (var m = 0; m <= 15; m++) m * 60], s.cool,
            orNone, (v) => s.copy(cool: v)),
        const SizedBox(height: 12),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 60)),
            onPressed: intervals.start,
            child: Text('Start, ${_long(s.total)}')),
        const SizedBox(height: 14),
        Text(
            'Du får lyd og vibrasjon ved hvert bytte. Det virker også med skjermen av, når telefonen har lyden på.',
            style: mutedText),
      ],
    );
  }
}

class _Clock extends StatelessWidget {
  final IntervalSpec s;

  /// Delen som er i gang, og millisekunder igjen av den.
  final (int, int)? position;
  final bool paused;
  const _Clock(this.s, this.position, this.paused);

  Future<void> _stop(BuildContext context) async {
    final n = intervals.roundsDone();
    if (n == 0) {
      if (await confirm(context, 'Avslutte økta?',
          'Ingen drag er fullført, så ingenting blir lagret.', 'Avslutt',
          destructive: true)) {
        intervals.stop(save: false);
      }
      return;
    }
    final save = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Avslutte økta?'),
              content: Text('Du har fullført $n av ${intervals.spec.rounds} drag.',
                  style: const TextStyle(fontSize: 17)),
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
    if (save != null && intervals.running) intervals.stop(save: save);
  }

  @override
  Widget build(BuildContext context) {
    final legs = s.legs, p = position;
    if (p == null) return const SizedBox();
    final leg = legs[p.$1], next = legs.elementAtOrNull(p.$1 + 1);
    final work = leg.phase == Phase.work;
    final left = (p.$2 / 1000).ceil();
    // Farge og ord sier det samme, så man ikke trenger å skille fargene.
    final back = work ? accent : surface;
    final front = work ? onAccent : ink;
    final after = legs.skip(p.$1 + 1).fold(0, (a, l) => a + l.seconds);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Tile(
          color: back,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(children: [
              Text(paused ? 'Stoppet' : leg.phase.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: front, fontSize: 32, fontWeight: FontWeight.w800)),
              if (leg.round > 0 && leg.phase != Phase.cool)
                Text(
                    work
                        ? 'Drag ${leg.round} av ${s.rounds}'
                        : 'Drag ${leg.round} av ${s.rounds} er ferdig',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: front, fontSize: 20)),
              SizedBox(
                height: 150,
                width: double.infinity,
                child: FittedBox(
                  child: Text(mmss(left),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                          color: front,
                          fontSize: 120,
                          fontWeight: FontWeight.w800,
                          fontFeatures: tabular)),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    value: 1 - p.$2 / (leg.seconds * 1000),
                    minHeight: 10,
                    color: front,
                    backgroundColor: front.withValues(alpha: .25)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        Text('Neste', textAlign: TextAlign.center, style: mutedText),
        Text(
            next == null
                ? 'Ferdig'
                : '${next.phase.label}, ${secondsFmt(next.seconds)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('${mmss(left + after)} igjen av økta',
            textAlign: TextAlign.center,
            style: mutedText.copyWith(fontFeatures: tabular)),
        const SizedBox(height: 24),
        FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 64)),
            onPressed: paused ? intervals.resume : intervals.pause,
            icon: Icon(paused
                ? CupertinoIcons.play_fill
                : CupertinoIcons.pause_fill),
            label: Text(paused ? 'Fortsett' : 'Stopp klokka')),
        const SizedBox(height: 12),
        OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
            onPressed: intervals.skip,
            child: Text(next == null ? 'Bli ferdig nå' : 'Hopp til neste')),
        const SizedBox(height: 12),
        TextButton(
            style: TextButton.styleFrom(
                foregroundColor: danger, minimumSize: const Size(0, 50)),
            onPressed: () => _stop(context),
            child: const Text('Avslutt økta')),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  final Workout w;
  const _Done(this.w);
  @override
  Widget build(BuildContext context) {
    final (rounds, work) = w.intervals!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
      children: [
        Icon(CupertinoIcons.checkmark_circle_fill, size: 84, color: good),
        const SizedBox(height: 16),
        const Text('Bra jobba!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(
            '$rounds drag på ${secondsFmt(work)}.\n${_long(w.duration.inSeconds)} til sammen.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, height: 1.4)),
        const SizedBox(height: 8),
        Text('Økta ligger i historikken.',
            textAlign: TextAlign.center, style: mutedText),
        const SizedBox(height: 28),
        FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Ferdig')),
      ],
    );
  }
}
