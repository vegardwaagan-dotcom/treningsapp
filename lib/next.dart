import 'data.dart';
import 'fasting.dart';

/// Når hvileuka etter en runde med RYP er over. Null når man ikke hviler.
DateTime? restUntil(DateTime now) {
  final p = store.plan, end = p?.ended;
  if (p == null || p.ryp == null || !p.finished || end == null) return null;
  final until = end.add(const Duration(days: 7));
  return until.isAfter(now) ? until : null;
}

/// Teksten på widgeten på hjemskjermen.
Map<String, String> widgetText(DateTime now) {
  final p = store.plan;
  if (store.active case final a?) {
    return {'title': a.name, 'text': 'Økt i gang', 'button': 'Fortsett'};
  }
  if (p != null && !p.finished) {
    return {
      'title': p.next.name,
      'text': 'Uke ${p.week}, økt ${p.done % p.perWeek + 1} av ${p.perWeek}',
      'button': 'Start',
    };
  }
  if (restUntil(now) case final until?) {
    return {
      'title': 'Hvileuke',
      'text': 'Til ${shortDate(until)}',
      'button': 'Åpne',
    };
  }
  return {'title': 'Treningsappen', 'text': 'Velg en økt', 'button': 'Åpne'};
}

/// Påminnelser på treningsdagene i åtte uker fram. Har man alt trent i dag,
/// kommer ikke dagens, og i hvileuka er det stille.
List<Reminder> trainReminders(DateTime now) {
  if (store.trainDays.isEmpty) return [];
  final p = store.plan, rest = restUntil(now);
  final trained = store.history.any((w) =>
      w.start.year == now.year &&
      w.start.month == now.month &&
      w.start.day == now.day);
  final text = p != null && !p.finished
      ? 'Neste økt er ${p.next.name}, uke ${p.week}.'
      : 'Klar for en økt?';
  return [
    for (var d = trained ? 1 : 0; d < 56; d++)
      if (DateTime(now.year, now.month, now.day + d, store.trainAt ~/ 60,
              store.trainAt % 60)
          case final at
          when store.trainDays.contains(at.weekday) &&
              at.isAfter(now) &&
              (rest == null || at.isAfter(rest)))
        Reminder(at, 21, 'I dag er det trening', text, channel: 'Treningsdager')
  ];
}
