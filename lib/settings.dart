import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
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
          ListenableBuilder(
            listenable: health,
            builder: (context, _) => !health.available
                ? const SizedBox()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        const Heading('Samsung Health'),
                        Card(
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
          Card(
            child: Column(children: [
              ListTile(
                  leading: const IconTile(CupertinoIcons.doc_on_clipboard, Area.drink),
                  title: const Text('Kopier sikkerhetskopi'),
                  onTap: () => _export(context)),
              const Divider(height: 1, indent: 62),
              ListTile(
                  leading: const IconTile(CupertinoIcons.tray_arrow_down, Area.food),
                  title: const Text('Hent inn sikkerhetskopi'),
                  onTap: () => _import(context)),
            ]),
          ),
          const Heading('App'),
          const Card(child: UpdateRow()),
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
    if (await confirm(
        context,
        'Erstatte alt i appen?',
        'Programmer og historikk byttes ut med sikkerhetskopien på utklippstavlen.',
        'Erstatt',
        destructive: true)) {
      final ok = store.import(raw);
      if (context.mounted) {
        toast(
            context,
            ok
                ? 'Sikkerhetskopien er hentet inn.'
                : 'Teksten er ikke en gyldig sikkerhetskopi. Ingenting er endret.');
      }
    }
  }
}
