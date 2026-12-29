import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoSwitch;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'backup.dart';
import 'data.dart';
import 'fasting.dart' show whenFmt;
import 'glass.dart';
import 'health.dart';
import 'health_page.dart';
import 'ui.dart';
import 'update.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Innstillinger')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const Heading('Utseende'),
          WheelField(
              label: 'Tema',
              options: {for (final t in AppTheme.values) t: t.label},
              value: AppTheme.current,
              onChanged: (t) {
                store.theme = t.name;
                store.save();
              }),
          const SizedBox(height: 10),
          WheelField(
              label: 'Tekststørrelse',
              options: {for (final t in TextSize.values) t: t.label},
              value: TextSize.current,
              onChanged: (t) {
                store.textSize = t.name;
                store.save();
              }),
          const Heading('Trening'),
          WheelField(
              label: 'Økter per uke',
              options: {
                for (var n = 1; n <= 7; n++) n: n == 1 ? '1 økt' : '$n økter'
              },
              value: store.weeklyGoal,
              onChanged: (n) {
                store.weeklyGoal = n;
                store.save();
              }),
          const Heading('Varsler'),
          const _Reminders(),
          const Heading('Hjemskjerm'),
          Tile(
            child: ListTile(
              leading: const IconTile(
                  CupertinoIcons.square_grid_2x2_fill, Area.training),
              title: const Text('Legg til widget'),
              subtitle: Text('Viser neste økt. Ett trykk starter den.',
                  style: mutedText),
              onTap: () => _pin(context),
            ),
          ),
          ListenableBuilder(
            listenable: health,
            builder: (context, _) => !health.available
                ? const SizedBox()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        const Heading('Samsung Health'),
                        Tile(
                          child: ListTile(
                            leading: const IconTile(
                                CupertinoIcons.heart_fill, Area.weight),
                            title: const Text('Velg funksjoner'),
                            subtitle: Text(
                                health.kinds.isEmpty
                                    ? 'Ingen valgt'
                                    : '${health.kinds.length} hentes, ${health.shares.length} sendes',
                                style: mutedText),
                            trailing: Icon(CupertinoIcons.chevron_forward,
                                size: 16, color: muted),
                            onTap: () => openHealthSetup(context),
                          ),
                        ),
                      ]),
          ),
          const Heading('Sikkerhetskopi'),
          const _AutoBackup(),
          const SizedBox(height: 12),
          Tile(
            child: Column(children: [
              ListTile(
                  leading: const IconTile(CupertinoIcons.folder_fill, Area.food),
                  title: const Text('Hent kopi fra en fil'),
                  onTap: () => _open(context)),
              const Divider(height: 1, indent: 62),
              ListTile(
                  leading: const IconTile(CupertinoIcons.doc_on_clipboard, Area.drink),
                  title: const Text('Kopier som tekst'),
                  onTap: () => _export(context)),
              const Divider(height: 1, indent: 62),
              ListTile(
                  leading: const IconTile(CupertinoIcons.tray_arrow_down, Area.drink),
                  title: const Text('Lim inn fra tekst'),
                  onTap: () => _import(context)),
            ]),
          ),
          const Heading('App'),
          const Tile(child: UpdateRow()),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: store.export()));
    if (context.mounted) {
      toast(context, 'Kopiert. Lim den inn i et notat eller en e-post.');
    }
  }

  Future<void> _import(BuildContext context) async {
    final raw = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!context.mounted) return;
    if (raw == null || !raw.trimLeft().startsWith('{')) {
      return toast(context,
          'Fant ingen sikkerhetskopi. Kopier teksten først, og prøv igjen.');
    }
    await _replace(context, raw);
  }

  Future<void> _open(BuildContext context) async {
    try {
      final raw = await ask<String>('pickFile');
      if (raw != null && context.mounted) await _replace(context, raw);
    } on PlatformException {
      if (context.mounted) toast(context, 'Fikk ikke åpnet filen.');
    }
  }

  Future<void> _pin(BuildContext context) async {
    final ok = await ask<bool>('pinWidget') ?? false;
    if (!ok && context.mounted) {
      toast(context,
          'Hold fingeren på hjemskjermen, velg Widgeter og finn Treningsappen.');
    }
  }

  Future<void> _replace(BuildContext context, String raw) async {
    if (await confirm(
        context,
        'Erstatte alt i appen?',
        'Programmer og historikk byttes ut med det som er i sikkerhetskopien.',
        'Erstatt',
        destructive: true)) {
      final ok = store.import(raw);
      if (context.mounted) {
        toast(
            context,
            ok
                ? 'Sikkerhetskopien er hentet inn.'
                : 'Dette er ikke en gyldig sikkerhetskopi. Ingenting er endret.');
      }
    }
  }
}

/// Treningsdager og ukesrapport.
class _Reminders extends StatelessWidget {
  const _Reminders();

  static const _days = {
    1: 'Mandag',
    2: 'Tirsdag',
    3: 'Onsdag',
    4: 'Torsdag',
    5: 'Fredag',
    6: 'Lørdag',
    7: 'Søndag',
  };

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final days = store.trainDays, at = store.trainAt;
    final clock =
        '${'${at ~/ 60}'.padLeft(2, '0')}:${'${at % 60}'.padLeft(2, '0')}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Tile(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Minn meg på å trene', style: titleText),
            const SizedBox(height: 4),
            Text(
                days.isEmpty
                    ? 'Velg dagene du vil trene.'
                    : 'Du får ikke varsel når du alt har trent den dagen, eller i hvileuka etter RYP.',
                style: mutedText),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final MapEntry(key: d, value: name) in _days.entries)
                FilterChip(
                    label: Text(name),
                    selected: days.contains(d),
                    onSelected: (v) {
                      if (v) native('askNotifications');
                      store.setTraining(
                          days: v ? {...days, d} : ({...days}..remove(d)));
                    }),
            ]),
            if (days.isNotEmpty) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final t = await pickTime(context, 'Når vil du bli minnet på det?',
                      DateTime(2026, 1, 1, at ~/ 60, at % 60));
                  if (t != null) store.setTraining(at: t.hour * 60 + t.minute);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Row(children: [
                    const Expanded(
                        child:
                            Text('Klokkeslett', style: TextStyle(fontSize: 17))),
                    Text(clock,
                        style: TextStyle(
                            color: accent,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            fontFeatures: tabular)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Tile(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: MergeSemantics(
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Ukesrapport', style: TextStyle(fontSize: 17)),
                      Text('Søndager kl. 18', style: mutedText),
                    ]),
              ),
              const SizedBox(width: 12),
              CupertinoSwitch(
                  value: store.reportReminder,
                  activeTrackColor: good,
                  onChanged: (v) {
                    if (v) native('askNotifications');
                    store.setReportReminder(v);
                  }),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Kopi i en mappe på telefonen, uten at man trenger å huske det.
class _AutoBackup extends StatelessWidget {
  const _AutoBackup();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: backup,
        builder: (context, _) {
          final error = backup.error, last = backup.last;
          return Tile(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Automatisk kopi', style: titleText),
                    const SizedBox(height: 4),
                    Text(
                        !backup.on
                            ? 'Velg en mappe, så lagrer appen en kopi der hver uke. De ${Backup.kept} nyeste blir liggende.'
                            : 'Mappe: ${backup.folder}',
                        style: mutedText),
                    if (backup.on)
                      Text(
                          backup.busy
                              ? 'Lagrer …'
                              : last == null
                                  ? 'Ingen kopi ennå'
                                  : 'Sist lagret ${whenFmt(last, DateTime.now())}',
                          style: mutedText),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(error,
                            style: TextStyle(color: danger, fontSize: 16)),
                      ),
                    if (backup.on) ...[
                      const SizedBox(height: 6),
                      WheelField(
                          label: 'Hvor ofte',
                          inCard: true,
                          options: Backup.intervals,
                          value: backup.days,
                          onChanged: backup.setDays),
                      const SizedBox(height: 6),
                      FilledButton.tonal(
                          onPressed: backup.busy ? null : backup.run,
                          child: const Text('Lagre en kopi nå')),
                      const SizedBox(height: 4),
                      TextButton(
                          onPressed: backup.choose,
                          child: const Text('Bytt mappe')),
                      TextButton(
                          style: TextButton.styleFrom(foregroundColor: danger),
                          onPressed: backup.turnOff,
                          child: const Text('Slå av')),
                    ] else ...[
                      const SizedBox(height: 12),
                      FilledButton(
                          onPressed: backup.choose,
                          child: const Text('Velg mappe')),
                    ],
                    const SizedBox(height: 8),
                    Text(
                        'Mister du telefonen, mister du også mappen, om den ikke synkroniseres til skyen.',
                        style: mutedText),
                  ]),
            ),
          );
        },
      );
}
