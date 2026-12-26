import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'ui.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final all = store.history.reversed.toList();
    if (all.isEmpty) {
      return Center(
          child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('Øktene dine havner her når du har fullført dem.',
                  textAlign: TextAlign.center, style: mutedText)));
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset(context)),
      itemCount: all.length,
      itemBuilder: (context, i) {
        final w = all[i];
        final first =
            i == 0 || monthFmt(all[i - 1].start) != monthFmt(w.start);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (first) Heading(cap(monthFmt(w.start))),
          Card(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              title: Text(w.name,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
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
      '${w.duration.inMinutes} min',
      '${w.doneSets.length} sett',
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
            for (final e in w.exs) ...[
              Heading(store.ex(e.exId).name),
              for (final (n, s) in e.sets.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 28, child: Text('${n + 1}', style: mutedText)),
                    Text(setFmt(store.ex(e.exId), s),
                        style: const TextStyle(
                            fontSize: 16, fontFeatures: tabular)),
                  ]),
                ),
            ],
          ],
        ),
      );
}
