import 'data.dart';
import 'ryp.dart';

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
  // En fullført runde med RYP, og en ny i uke 3.
  store.createRyp(Ryp.grunn);
  for (final (n, e) in store.plan!.weightExercises.indexed) {
    store.setTest(e.id, 30.0 + 10 * (n % 6));
  }
  for (var i = 0; i < 25; i++) {
    if (store.plan!.finished) store.nextRound(raise: true);
    store.startPlanWorkout();
    for (final s in store.active!.exs.expand((e) => e.sets)) {
      s.done = true;
    }
    store.finishWorkout();
  }
  store.setNote(store.plan!.weightExercises.first.id, 'Stativ i hull 12');
}
