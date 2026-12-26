import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'diary.dart';
import 'food.dart';
import 'ui.dart';

/// Lengre faster enn et døgn bør følges av helsepersonell.
const fastLengths = [12, 14, 16, 18, 20, 24];

/// Valgene for faste, og fasten som pågår.
class Fasting {
  DateTime? start; // null når ingen faste pågår
  int hours;

  /// Timer mellom påminnelser om drikke. 0 er av.
  int drinkEvery;
  bool saltReminder;

  /// Mål for drikke per dag, i milliliter.
  int goal;

  /// Det som er drukket på [waterDay].
  int water;
  DateTime? waterDay;

  Fasting(
      {this.start,
      this.hours = 16,
      this.drinkEvery = 2,
      this.saltReminder = true,
      this.goal = 2000,
      this.water = 0,
      this.waterDay});

  factory Fasting.fromJson(Map<String, dynamic> j) => Fasting(
      start: j['start'] == null ? null : DateTime.parse(j['start'] as String),
      hours: (j['hours'] as int).clamp(1, 24),
      drinkEvery: (j['drinkEvery'] as int).clamp(0, 12),
      saltReminder: j['saltReminder'] as bool,
      goal: max(j['goal'] as int, 500),
      water: j['water'] as int,
      waterDay: j['waterDay'] == null
          ? null
          : DateTime.parse(j['waterDay'] as String));

  Map<String, dynamic> toJson() => {
        'start': start?.toIso8601String(),
        'hours': hours,
        'drinkEvery': drinkEvery,
        'saltReminder': saltReminder,
        'goal': goal,
        'water': water,
        'waterDay': waterDay?.toIso8601String().substring(0, 10),
      };

  DateTime? get end => start?.add(Duration(hours: hours));

  int get waterToday => waterDay == today() ? water : 0;

  void drink(int ml) {
    water = max(0, waterToday + ml);
    waterDay = today();
  }
}

class Reminder {
  final DateTime at;
  final int id; // samme id erstatter forrige varsel av samme slag
  final String title, text;
  const Reminder(this.at, this.id, this.title, this.text);

  Map<String, dynamic> toJson() => {
        'at': at.millisecondsSinceEpoch,
        'id': id,
        'title': title,
        'text': text,
      };
}

bool _night(DateTime t) => t.hour >= 22 || t.hour < 7;

/// Påminnelsene som gjenstår etter [now]. Drikke og salt varsles ikke om
/// natta, men slutten på fasten gjør det alltid.
List<Reminder> remindersFor(Fasting f, DateTime now) {
  final start = f.start, end = f.end;
  if (start == null || end == null) return [];
  final list = <Reminder>[];
  if (f.drinkEvery > 0) {
    final step = Duration(hours: f.drinkEvery);
    for (var t = start.add(step); t.isBefore(end); t = t.add(step)) {
      if (!_night(t)) {
        list.add(Reminder(t, 10, 'Tid for å drikke',
            'Ta et glass vann. Kaffe og te uten sukker og melk går også bra.'));
      }
    }
  }
  if (f.saltReminder) {
    var t = start.add(Duration(minutes: f.hours * 30));
    if (_night(t)) {
      t = DateTime(t.year, t.month, t.day + (t.hour >= 22 ? 1 : 0), 7, 30);
    }
    if (t.isBefore(end)) {
      list.add(Reminder(t, 11, 'Husk salt og væske',
          'Er du svimmel eller har hodepine, kan du ta en kopp buljong. Hold deg under $maxSalt g salt i døgnet.'));
    }
  }
  list.add(Reminder(end, 12, 'Fasten er ferdig',
      'Du har fastet i ${f.hours} timer. Begynn gjerne med et lett måltid.'));
  return list.where((r) => r.at.isAfter(now)).toList()
    ..sort((a, b) => a.at.compareTo(b.at));
}

String _two(int n) => n.toString().padLeft(2, '0');

/// For eksempel «i morgen kl. 12:00».
String whenFmt(DateTime t, DateTime now) {
  final days = DateTime.utc(t.year, t.month, t.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  final day = switch (days) {
    0 => 'i dag',
    1 => 'i morgen',
    -1 => 'i går',
    _ => dayFmt(t),
  };
  return '$day kl. ${_two(t.hour)}:${_two(t.minute)}';
}

String _liters(int ml) => formatNum(ml / 1000, 'liter', decimals: 2)
    .replaceFirst(RegExp(r'(?<=,\d)0(?= )'), '')
    .replaceFirst(',0 ', ' ');

class FastingPage extends StatefulWidget {
  const FastingPage({super.key});
  @override
  State<FastingPage> createState() => _FastingPageState();
}

class _FastingPageState extends State<FastingPage> {
  late final Timer tick;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(
        const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    tick.cancel();
    super.dispose();
  }

  void _start() {
    store.changeFasting((f) => f.start = DateTime.now());
    native('askNotifications');
  }

  Future<void> _stop() async {
    final f = store.fasting;
    if (f.end!.isAfter(DateTime.now()) &&
        !await confirm(context, 'Avslutte fasten?',
            'Du er ikke ferdig ennå. Påminnelsene stopper også.', 'Avslutt')) {
      return;
    }
    store.changeFasting((f) => f.start = null);
  }

  Future<void> _changeStart(DateTime start) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
      helpText: 'Når begynte du?',
      cancelText: 'Avbryt',
      confirmText: 'Lagre',
      hourLabelText: 'Time',
      minuteLabelText: 'Minutt',
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!),
    );
    if (t == null) return;
    final now = DateTime.now();
    var s = DateTime(now.year, now.month, now.day, t.hour, t.minute);
    // Et klokkeslett som ikke har vært ennå, må gjelde i går.
    if (s.isAfter(now)) {
      s = DateTime(now.year, now.month, now.day - 1, t.hour, t.minute);
    }
    store.changeFasting((f) => f.start = s);
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final f = store.fasting, now = DateTime.now();
    final (salt, _) = sumOf(
        store.eaten.where((e) => e.day == today()), Nutrient.salt.of);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        const Heading('Faste'),
        ..._clock(f, now),
        const SizedBox(height: 24),
        _Box(
          title: 'Drikke i dag: ${_liters(f.waterToday)} av ${_liters(f.goal)}',
          value: f.waterToday / f.goal,
          color: Nutrient.protein.color,
          children: [
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final (label, ml) in const [
                ('+ Glass, 2 dl', 200),
                ('+ Flaske, 5 dl', 500),
                ('− 1 dl', -100),
              ])
                ActionChip(
                    label: Text(label),
                    onPressed: ml < 0 && f.waterToday == 0
                        ? null
                        : () => store.changeFasting((f) => f.drink(ml))),
            ]),
            const SizedBox(height: 8),
            const Text(
                'Vann, kullsyrevann, svart kaffe og te uten sukker passer under faste. '
                'Voksne trenger omtrent 2 liter (kvinner) eller 2,5 liter (menn) i døgnet. '
                'Noe kommer vanligvis fra maten. Drikk mer når du trener eller det er varmt.',
                style: mutedText),
            const SizedBox(height: 8),
            _Choices(
                label: 'Mål',
                options: const {2000: '2 liter', 2500: '2,5 liter'},
                value: f.goal,
                onChanged: (v) => store.changeFasting((f) => f.goal = v)),
          ],
        ),
        const SizedBox(height: 12),
        _Box(
          title: 'Salt i dag: ${formatNum(salt, 'g')} av høyst $maxSalt g',
          value: salt / maxSalt,
          color: Nutrient.salt.color,
          children: [
            Text(
                salt > maxSalt
                    ? 'Du er over rådet for i dag, så du trenger ikke mer salt.'
                    : 'De fleste får nok salt fra måltidene og trenger ikke ekstra under en faste på opptil et døgn. '
                        'Blir du svimmel eller får hodepine, kan du ta en kopp buljong. Før den i dagboka, så telles saltet med.',
                style: mutedText),
          ],
        ),
        const Heading('Påminnelser'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Choices(
                      label: 'Drikke',
                      options: const {
                        0: 'Av',
                        1: 'Hver time',
                        2: 'Hver 2. time',
                        3: 'Hver 3. time'
                      },
                      value: f.drinkEvery,
                      onChanged: (v) =>
                          store.changeFasting((f) => f.drinkEvery = v)),
                  const SizedBox(height: 8),
                  _Choices(
                      label: 'Salt',
                      options: const {false: 'Av', true: 'Halvveis i fasten'},
                      value: f.saltReminder,
                      onChanged: (v) =>
                          store.changeFasting((f) => f.saltReminder = v)),
                  const SizedBox(height: 8),
                  const Text(
                      'Du varsles mens fasten pågår, men ikke mellom kl. 22 og 07. Når fasten er ferdig, får du alltid beskjed.',
                      style: mutedText),
                ]),
          ),
        ),
        const Heading('Når du ikke bør faste'),
        const Text(
            'Ikke fast hvis du er gravid, ammer, er under 18 år, er undervektig, eller har eller har hatt en spiseforstyrrelse. '
            'Snakk med legen først hvis du har diabetes, hjerte- eller nyresykdom, høyt blodtrykk eller bruker faste medisiner. '
            'Avslutt fasten hvis du føler deg dårlig.',
            style: mutedText),
        const SizedBox(height: 12),
        const Text(
            'Drikke: EFSA. Salt: Helsedirektoratet. Rådene er generelle og erstatter ikke lege.',
            style: TextStyle(color: muted, fontSize: 12)),
      ],
    );
  }

  List<Widget> _clock(Fasting f, DateTime now) {
    final start = f.start;
    if (start == null) {
      return [
        _Choices(
            label: 'Hvor lenge vil du faste?',
            options: {for (final h in fastLengths) h: '$h timer'},
            value: f.hours,
            onChanged: (v) => store.changeFasting((f) => f.hours = v)),
        const SizedBox(height: 8),
        Text(
            'Starter du nå, er du ferdig ${whenFmt(now.add(Duration(hours: f.hours)), now)}.',
            style: mutedText),
        const SizedBox(height: 16),
        SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed: _start, child: const Text('Start fasten'))),
      ];
    }
    final gone = now.difference(start), end = f.end!;
    final finished = !end.isAfter(now);
    return [
      Center(
        child: SizedBox.square(
          dimension: 200,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
                value: (gone.inSeconds / (f.hours * 3600)).clamp(0, 1),
                strokeWidth: 14,
                color: finished ? good : accent,
                backgroundColor: surface2),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${gone.inHours}:${_two(gone.inMinutes % 60)}',
                    style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular)),
                Text('av ${f.hours} timer', style: mutedText),
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      Text(
          finished
              ? 'Ferdig! Du nådde målet ${whenFmt(end, now)}.'
              : 'Ferdig ${whenFmt(end, now)}',
          textAlign: TextAlign.center,
          style: titleText),
      Center(
        child: TextButton(
            onPressed: () => _changeStart(start),
            child: Text('Startet ${whenFmt(start, now)}. Endre')),
      ),
      const SizedBox(height: 8),
      SizedBox(
          width: double.infinity,
          child: FilledButton(
              onPressed: _stop, child: const Text('Avslutt fasten'))),
    ];
  }
}

class _Box extends StatelessWidget {
  final String title;
  final double value;
  final Color color;
  final List<Widget> children;
  const _Box(
      {required this.title,
      required this.value,
      required this.color,
      required this.children});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            LinearProgressIndicator(
                value: value.clamp(0, 1),
                color: color,
                backgroundColor: surface2,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4)),
            const SizedBox(height: 12),
            ...children,
          ]),
        ),
      );
}

class _Choices<T> extends StatelessWidget {
  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  const _Choices(
      {required this.label,
      required this.options,
      required this.value,
      required this.onChanged});
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final MapEntry(:key, value: text) in options.entries)
            ChoiceChip(
                label: Text(text),
                showCheckmark: false,
                selected: key == value,
                onSelected: (_) => onChanged(key)),
        ]),
      ]);
}
