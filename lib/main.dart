import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoSlidingSegmentedControl;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'backup.dart';
import 'body.dart';
import 'data.dart';
import 'demo.dart';
import 'diary.dart';
import 'dinners.dart';
import 'fasting.dart';
import 'food.dart';
import 'garmin.dart';
import 'glass.dart';
import 'health.dart';
import 'health_page.dart';
import 'history.dart';
import 'home.dart';
import 'interval.dart';
import 'interval_page.dart';
import 'next.dart';
import 'progress.dart';
import 'report.dart';
import 'trip.dart';
import 'trip_page.dart';
import 'ui.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  await garmin.load();
  await health.load();
  await intervals.load();
  await trips.load();
  await backup.load();
  await loadGlass();
  if (const bool.fromEnvironment('DEMO')) seedDemo();
  runApp(const App());
  checkQuietly();
}

final navigator = GlobalKey<NavigatorState>();

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late var shown = AppTheme.current;
  late var data = buildTheme(shown.palette);
  late final AppLifecycleListener life;

  @override
  void initState() {
    super.initState();
    store.addListener(_check);
    // Nye helsedata når appen hentes fram igjen.
    life = AppLifecycleListener(onResume: () {
      health.refresh();
      backup.runIfDue();
      _widget();
      _open();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _open();
      _widget();
      backup.runIfDue();
    });
    store.addListener(_widget);
  }

  String? _shownOnWidget;

  /// Holder widgeten på hjemskjermen oppdatert.
  void _widget() {
    final text = jsonEncode(widgetText(DateTime.now()));
    if (text == _shownOnWidget) return;
    _shownOnWidget = text;
    native('widget', text);
  }

  /// Går til siden varselet som ble trykket på, gjelder.
  Future<void> _open() async {
    var page = await ask<String>('opened');
    final nav = navigator.currentState;
    if (page == null || nav == null) return;
    if (page == 'intervall' && intervals.running && intervals.inTrip) {
      page = 'tur';
    }
    // Er siden alt framme, åpnes den ikke en gang til.
    var there = false;
    nav.popUntil((r) {
      there = r.settings.name == page;
      return true;
    });
    if (there || !nav.mounted) return;
    switch (page) {
      case 'okt':
        openNext(nav.context);
      case 'tur' when trips.running:
        openTrip(nav.context);
      case 'rapport':
        openReport(nav.context);
      case 'intervall' when intervals.running || intervals.saved != null:
        openIntervals(nav.context);
    }
  }

  @override
  void dispose() {
    life.dispose();
    store.removeListener(_check);
    store.removeListener(_widget);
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
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        theme: data,
        scrollBehavior: const AppScroll(),
        builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemBars,
            child: StoreScope(
                child: ListenableBuilder(
                    listenable: store,
                    child: child,
                    builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                            textScaler: TextSize.current
                                .apply(MediaQuery.textScalerOf(context))),
                        child: child!)))),
        home: const Shell(),
      );
}

const _tabs = [
  (CupertinoIcons.house_fill, 'Hjem'),
  (Icons.fitness_center, 'Trening'),
  (Icons.restaurant, 'Mat'),
  (CupertinoIcons.heart_fill, 'Helse'),
];

/// Fargen øverst i hver fane.
const _glow = [Area.drink, Area.training, Area.food, Area.weight];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  /// Hvilken del som er åpen i hver fane.
  final parts = [0, 0, 0, 0];

  void _go(int to, [int? part]) => setState(() {
        tab = to;
        if (part != null) parts[to] = part;
      });

  Widget _section(String title, List<(String, Widget)> pages) => _Section(
      title: title,
      pages: pages,
      index: parts[tab],
      onChanged: (i) => _go(tab, i));

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: tab == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _go(0);
        },
        child: Scaffold(
          body: Glow(
           color: _glow[tab],
           child: SafeArea(
            bottom: false,
            child: switch (tab) {
              0 => HomePage(go: _go),
              1 => _section('Trening', const [
                  ('Programmer', ProgramsPage()),
                  ('Framgang', ProgressPage()),
                  ('Historikk', HistoryPage()),
                ]),
              2 => _section('Mat', const [
                  ('Dagbok', DiaryPage()),
                  ('Matvarer', FoodPage()),
                  ('Middager', DinnersPage()),
                  ('Faste', FastingPage()),
                ]),
              _ => _section('Helse', const [
                  ('Health', HealthPage()),
                  ('Vekt', BodyPage()),
                ]),
            },
           ),
          ),
          extendBody: palette.glass,
          bottomNavigationBar: palette.glass
              ? GlassTabBar(index: tab, onChanged: _go, tabs: _tabs)
              : NavigationBar(
                  backgroundColor: surface,
                  selectedIndex: tab,
                  onDestinationSelected: _go,
                  destinations: [
                    for (final (icon, label) in _tabs)
                      NavigationDestination(icon: Icon(icon), label: label),
                  ],
                ),
        ),
      );
}

/// En fane med flere deler: tittel, bryter og siden som er valgt.
class _Section extends StatelessWidget {
  final String title;
  final List<(String, Widget)> pages;
  final int index;
  final ValueChanged<int> onChanged;
  const _Section(
      {required this.title,
      required this.pages,
      required this.index,
      required this.onChanged});
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PageTitle(title),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<int>(
              backgroundColor: surface2,
              thumbColor: palette.brightness == Brightness.light
                  ? surface
                  : palette.outline,
              children: {
                for (final (i, (text, _)) in pages.indexed)
                  i: Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 2),
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(text,
                          style: TextStyle(
                              color: ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w600)))),
              },
              groupValue: index,
              onValueChanged: (i) => onChanged(i!),
            ),
          ),
        ),
        Expanded(child: pages[index].$2),
      ]);
}
