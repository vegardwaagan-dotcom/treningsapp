import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'demo.dart';
import 'diary.dart';
import 'fasting.dart';
import 'food.dart';
import 'history.dart';
import 'home.dart';
import 'progress.dart';
import 'ui.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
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
              1 => const HistoryPage(),
              2 => const ProgressPage(),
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
                  icon: Icon(Icons.history), label: 'Historikk'),
              NavigationDestination(
                  icon: Icon(Icons.show_chart), label: 'Framgang'),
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
