import 'data.dart';

/// Eksempeldata for utvikling: flutter run --dart-define=DEMO=true
void seedDemo() {
  if (store.history.isNotEmpty) return;
  final now = DateTime.now();
  final progs = store.programs.take(2).toList();
  for (var n = 0; n < 24; n++) {
    final daysAgo = (23 - n) * 7 ~/ 3 + 1;
    final s = DateTime(now.year, now.month, now.day - daysAgo, 17, 30);
    final p = progs[n % 2];
    store.history.add(Workout(p.name, s, [
      for (final i in p.items)
        WorkoutEx(i.exId, i.reps, i.rest, [
          for (var k = 0; k < i.sets; k++)
            SetLog(
                kg: store.ex(i.exId).kind == Kind.vekt
                    ? 40 + (n ~/ 2) * 2.5 - (n % 7 == 0 ? 2.5 : 0)
                    : null,
                reps: i.reps + (store.ex(i.exId).kind == Kind.tid ? n : 0),
                done: true)
        ])
    ], end: s.add(Duration(minutes: 52 + n % 9))));
  }
  store.save();
}
