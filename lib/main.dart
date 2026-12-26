import 'package:material_ui/material_ui.dart';

import 'body.dart';
import 'data.dart';
import 'demo.dart';
import 'diary.dart';
import 'fasting.dart';
import 'food.dart';
import 'garmin.dart';
import 'history.dart';
import 'home.dart';
import 'progress.dart';
import 'ui.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  await garmin.load();
  if (const bool.fromEnvironment('DEMO')) seedDemo();
  runApp(const App());
  checkQuietly();
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Treningsappen',
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (_, child) => StoreScope(child: child!),
        home: const Shell(),
      );
}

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
          bottomNavigationBar: NavigationBar(
            backgroundColor: surface,
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.fitness_center), label: 'Trening'),
              NavigationDestination(
                  icon: Icon(Icons.show_chart), label: 'Framgang'),
              NavigationDestination(
                  icon: Icon(Icons.monitor_weight_outlined), label: 'Vekt'),
              NavigationDestination(
                  icon: Icon(Icons.restaurant), label: 'Kosthold'),
              NavigationDestination(
                  icon: Icon(Icons.donut_large), label: 'Dagbok'),
              NavigationDestination(
                  icon: Icon(Icons.hourglass_bottom), label: 'Faste'),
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
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Grafer')),
                ButtonSegment(value: true, label: Text('Historikk')),
              ],
              selected: {history},
              onSelectionChanged: (v) => setState(() => history = v.first),
            ),
          ),
        ),
        Expanded(child: history ? const HistoryPage() : const ProgressPage()),
      ]);
}
