import 'package:material_ui/material_ui.dart';

import 'data.dart';

const bg = Color(0xFF121211);
const surface = Color(0xFF1E1D1B);
const surface2 = Color(0xFF2C2A27);
const accent = Color(0xFFFF7A45);
const onAccent = Color(0xFF1A0D06);
const ink = Color(0xFFF4F1EC);
const muted = Color(0xFFA8A39A);
const good = Color(0xFF63CB90);
const danger = Color(0xFFFF8A80);

final theme = ThemeData(
  useMaterial3: true,
  colorScheme: const ColorScheme.dark(
    primary: accent,
    onPrimary: onAccent,
    secondary: accent,
    onSecondary: onAccent,
    secondaryContainer: Color(0xFF4A2A1B),
    onSecondaryContainer: ink,
    surface: bg,
    onSurface: ink,
    onSurfaceVariant: muted,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: surface,
    surfaceContainerHighest: surface2,
    outline: Color(0xFF57534C),
    outlineVariant: Color(0xFF38352F),
    error: danger,
    onError: onAccent,
  ),
  scaffoldBackgroundColor: bg,
  cardTheme: CardThemeData(
    color: surface,
    elevation: 0,
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ),
  filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          textStyle:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
  snackBarTheme: const SnackBarThemeData(
      backgroundColor: surface2,
      contentTextStyle: TextStyle(color: ink),
      behavior: SnackBarBehavior.floating),
);

const tabular = [FontFeature.tabularFigures()];
const mutedText = TextStyle(color: muted, fontSize: 14);
const titleText = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);

class Heading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const Heading(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 10),
        child: Row(children: [
          Expanded(child: Text(text, style: titleText)),
          ?trailing,
        ]),
      );
}

Future<bool> confirm(
        BuildContext context, String title, String body, String yes,
        {bool destructive = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Avbryt')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(yes,
                  style: TextStyle(color: destructive ? danger : accent))),
        ],
      ),
    ) ??
    false;

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Gir widgets tilgang til endringer i [store]. En widget som viser data
/// derfra, må kalle [watch] i build; ellers tegnes den ikke på nytt når den
/// er const.
class StoreScope extends InheritedNotifier<Store> {
  StoreScope({super.key, required super.child}) : super(notifier: store);

  static void watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>();
}
