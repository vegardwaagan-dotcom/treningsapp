import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'body.dart';
import 'data.dart';
import 'demo.dart';
import 'diary.dart';
import 'fasting.dart';
import 'food.dart';
import 'garmin.dart';
import 'glass.dart';
import 'history.dart';
import 'home.dart';
import 'progress.dart';
import 'ui.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  await garmin.load();
  await loadGlass();
  if (const bool.fromEnvironment('DEMO')) seedDemo();
  runApp(const App());
  checkQuietly();
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late var shown = AppTheme.current;
  late var data = buildTheme(shown.palette);

  @override
  void initState() {
    super.initState();
    store.addListener(_check);
  }

  @override
  void dispose() {
    store.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (shown == AppTheme.current) return;
    setState(() {
      shown = AppTheme.current;
      data = buildTheme(shown.palette);
    });
    // Fargene leses rett fra temaet, så alt som vises må bygges på nytt.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Treningsappen',
        debugShowCheckedModeBanner: false,
        theme: data,
        scrollBehavior: const AppScroll(),
        builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemBars, child: StoreScope(child: child!)),
        home: const Shell(),
      );
}

const _tabs = [
  (Icons.fitness_center, 'Trening'),
  (Icons.show_chart, 'Framgang'),
  (Icons.monitor_weight_outlined, 'Vekt'),
  (Icons.restaurant, 'Kosthold'),
  (Icons.donut_large, 'Dagbok'),
  (Icons.hourglass_bottom, 'Faste'),
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: tab == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => tab = 0);
        },
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: switch (tab) {
              0 => const HomePage(),
              1 => const ResultsPage(),
              2 => const BodyPage(),
              3 => const FoodPage(),
              4 => const DiaryPage(),
              _ => const FastingPage(),
            },
          ),
          extendBody: palette.glass,
          bottomNavigationBar: palette.glass
              ? GlassTabBar(
                  index: tab,
                  onChanged: (i) => setState(() => tab = i),
                  tabs: _tabs)
              : NavigationBar(
                  backgroundColor: surface,
                  selectedIndex: tab,
                  onDestinationSelected: (i) => setState(() => tab = i),
                  destinations: [
                    for (final (icon, label) in _tabs)
                      NavigationDestination(icon: Icon(icon), label: label),
                  ],
                ),
        ),
      );
}

/// Grafer og økthistorikk i samme fane, så menyen får plass til resten.
class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key});
  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  bool history = false;
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<bool>(
              backgroundColor: surface2,
              thumbColor: palette.brightness == Brightness.light
                  ? surface
                  : palette.outline,
              children: {
                for (final (value, text) in const [
                  (false, 'Grafer'),
                  (true, 'Historikk')
                ])
                  value: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(text,
                          style: TextStyle(
                              color: ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w600))),
              },
              groupValue: history,
              onValueChanged: (v) => setState(() => history = v!),
            ),
          ),
        ),
        Expanded(child: history ? const HistoryPage() : const ProgressPage()),
      ]);
}
