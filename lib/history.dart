import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'health.dart';
import 'interval.dart';
import 'trip_page.dart';
import 'ui.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  Future<void> _clear(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final n = store.history.length;
    if (!await confirm(
        context,
        'Slette all historikk?',
        '${n == 1 ? 'Den ene økta' : 'Alle $n øktene'} slettes. Framgang, rekorder, ukemål og uker på rad starter også på nytt. '
            '${health.shares.containsKey(HealthShare.workouts) ? 'Øktene appen har sendt til Health, slettes også der. ' : ''}'
            'Programmet du følger, beholdes.',
        'Slett alt',
        destructive: true)) {
      return;
    }
    final old = store.clearHistory();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: const Text('Historikken er slettet.'),
          duration: const Duration(seconds: 10),
          persist: false,
          action: SnackBarAction(
              label: 'Angre', onPressed: () => store.restoreHistory(old))));
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final all = store.history.reversed.toList();
    if (all.isEmpty) {
      return const Empty(
          Icons.history, 'Øktene dine havner her når du har fullført dem.');
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset(context)),
      itemCount: all.length + 1,
      itemBuilder: (context, n) {
        if (n == 0) {
          return Row(children: [
            Expanded(
                child: Text(all.length == 1 ? '1 økt' : '${all.length} økter',
                    style: mutedText)),
            TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: danger),
                onPressed: () => _clear(context),
                icon: const Icon(CupertinoIcons.trash, size: 18),
                label: const Text('Slett alt')),
          ]);
        }
        final i = n - 1, w = all[i];
        final first =
            i == 0 || monthFmt(all[i - 1].start) != monthFmt(w.start);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (first) Heading(cap(monthFmt(w.start))),
          Tile(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              title: Text(w.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${cap(dayFmt(w.start))}\n${_summary(w)}',
                  style: mutedText),
              isThreeLine: true,
              trailing: Icon(Icons.chevron_right, color: muted),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => WorkoutDetail(w))),
            ),
          ),
          const SizedBox(height: 10),
        ]);
      },
    );
  }
}

String _summary(Workout w) => [
      if (w.trip case final t?) tripSummary(t) else '${w.duration.inMinutes} min',
      if (w.intervals case (final n, final s)) '$n drag på ${secondsFmt(s)}',
      if (w.exs.isNotEmpty) '${w.doneSets.length} sett',
      if (w.volume > 0) '${thousands(w.volume)} kg',
    ].join(', ');

class WorkoutDetail extends StatelessWidget {
  final Workout w;
  const WorkoutDetail(this.w, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(w.name), actions: [
          IconButton(
            tooltip: 'Slett økt',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await confirm(context, 'Slette økta?',
                  'Økta fjernes fra historikken og statistikken.', 'Slett',
                  destructive: true)) {
                store.history.remove(w);
                store.save();
                nav.pop();
              }
            },
          ),
        ]),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            Text('${cap(dayFmt(w.start))} ${w.start.year}\n${_summary(w)}',
                style: mutedText),
            if (w.trip != null) ...[const SizedBox(height: 14), TripView(w)],
            for (final e in w.exs) ...[
              Heading(store.ex(e.exId).name),
              Group(children: [
                for (final (n, s) in e.sets.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 13),
                    child: Row(children: [
                      SizedBox(
                        width: MediaQuery.textScalerOf(context).scale(72),
                        child: Text(s.drop ? 'Dropp' : 'Sett ${n + 1}',
                            style: mutedText),
                      ),
                      Expanded(
                        child: Text(setFmt(store.ex(e.exId), s),
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                                fontFeatures: tabular)),
                      ),
                    ]),
                  ),
              ]),
            ],
          ],
        ),
      );
}
