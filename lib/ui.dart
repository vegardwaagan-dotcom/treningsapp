import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'glass.dart';

/// Fargene og formene i et tema.
class Palette {
  final bool glass;
  final Brightness brightness;
  final Color bg, surface, surface2, accent, onAccent, ink, muted;
  final Color good, danger, selected, outline, line, bar;
  const Palette(
      {this.glass = false,
      this.brightness = Brightness.dark,
      required this.bg,
      required this.surface,
      required this.surface2,
      required this.accent,
      required this.onAccent,
      required this.ink,
      required this.muted,
      required this.good,
      required this.danger,
      required this.selected,
      required this.outline,
      required this.line,
      required this.bar});
}

/// Temaene i den rekkefølgen de vises. Navnet på verdien lagres.
enum AppTheme {
  // Systemfargene til Apple.
  glass(
      'Liquid Glass',
      Palette(
          glass: true,
          bg: Color(0xFF000000),
          surface: Color(0xFF1C1C1E),
          surface2: Color(0xFF2C2C2E),
          accent: Color(0xFF0091FF),
          onAccent: Color(0xFFFFFFFF),
          ink: Color(0xFFFFFFFF),
          muted: Color(0xFF98989F),
          good: Color(0xFF30D158),
          danger: Color(0xFFFF4245),
          selected: Color(0xFF0A3A66),
          outline: Color(0xFF545458),
          line: Color(0xFF38383A),
          bar: Color(0xFF0B5C9E))),
  glassLight(
      'Liquid Glass, lys',
      Palette(
          glass: true,
          brightness: Brightness.light,
          bg: Color(0xFFF2F2F7),
          surface: Color(0xFFFFFFFF),
          surface2: Color(0xFFE5E5EA),
          accent: Color(0xFF0088FF),
          onAccent: Color(0xFFFFFFFF),
          ink: Color(0xFF000000),
          muted: Color(0xFF6C6C70),
          good: Color(0xFF248A3D),
          danger: Color(0xFFD70015),
          selected: Color(0xFFCCE7FF),
          outline: Color(0xFFC6C6C8),
          line: Color(0xFFD1D1D6),
          bar: Color(0xFF8CC8FF))),
  original(
      'Varm mørk',
      Palette(
          bg: Color(0xFF121211),
          surface: Color(0xFF1E1D1B),
          surface2: Color(0xFF2C2A27),
          accent: Color(0xFFFF7A45),
          onAccent: Color(0xFF1A0D06),
          ink: Color(0xFFF4F1EC),
          muted: Color(0xFFA8A39A),
          good: Color(0xFF63CB90),
          danger: Color(0xFFFF8A80),
          selected: Color(0xFF4A2A1B),
          outline: Color(0xFF57534C),
          line: Color(0xFF38352F),
          bar: Color(0xFFA65434)));

  final String label;
  final Palette palette;
  const AppTheme(this.label, this.palette);

  static AppTheme get current =>
      values.asNameMap()[store.theme] ?? AppTheme.glass;
}

Palette get palette => AppTheme.current.palette;
Color get bg => palette.bg;
Color get surface => palette.surface;
Color get surface2 => palette.surface2;
Color get accent => palette.accent;
Color get onAccent => palette.onAccent;
Color get ink => palette.ink;
Color get muted => palette.muted;
Color get good => palette.good;
Color get danger => palette.danger;

/// Ikonene i statuslinja må synes mot bakgrunnen.
SystemUiOverlayStyle get systemBars =>
    (palette.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent);

ThemeData buildTheme(Palette p) {
  final radius = p.glass ? 26.0 : 16.0;
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: p.glass ? 'Inter' : null,
    colorScheme: ColorScheme(
      brightness: p.brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accent,
      onSecondary: p.onAccent,
      secondaryContainer: p.selected,
      onSecondaryContainer: p.ink,
      surface: p.bg,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.surface2,
      outline: p.outline,
      outlineVariant: p.line,
      error: p.danger,
      onError: p.onAccent,
    ),
    scaffoldBackgroundColor: p.bg,
    splashFactory: p.glass ? NoSplash.splashFactory : null,
    pageTransitionsTheme: p.glass
        ? const PageTransitionsTheme(builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder()
          })
        : null,
    appBarTheme: AppBarTheme(
      systemOverlayStyle: systemBars,
      centerTitle: p.glass ? true : null,
      backgroundColor: p.glass ? p.bg : null,
      surfaceTintColor: p.glass ? Colors.transparent : null,
      titleTextStyle: p.glass
          ? TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: p.ink)
          : null,
    ),
    actionIconTheme: p.glass
        ? ActionIconThemeData(
            backButtonIconBuilder: (_) =>
                const Icon(CupertinoIcons.chevron_back))
        : null,
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
    ),
    dialogTheme: p.glass
        ? DialogThemeData(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(34)))
        : null,
    bottomSheetTheme: p.glass
        ? const BottomSheetThemeData(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(34))))
        : null,
    chipTheme: p.glass
        ? ChipThemeData(
            shape: const StadiumBorder(),
            side: BorderSide.none,
            backgroundColor: p.surface2,
            disabledColor: p.surface2.withValues(alpha: .5),
            selectedColor: p.selected)
        : null,
    checkboxTheme:
        p.glass ? const CheckboxThemeData(shape: CircleBorder()) : null,
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: Size(64, p.glass ? 50 : 48),
            textStyle: TextStyle(
                fontFamily: p.glass ? 'Inter' : null,
                fontSize: p.glass ? 17 : 16,
                fontWeight: FontWeight.w600))),
    snackBarTheme: SnackBarThemeData(
        backgroundColor: p.surface2,
        contentTextStyle:
            TextStyle(color: p.ink, fontFamily: p.glass ? 'Inter' : null),
        shape: p.glass
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))
            : null,
        behavior: SnackBarBehavior.floating),
  );
}

/// iPhone-temaene fjærer i enden av lista, det gamle strekker som Android.
class AppScroll extends MaterialScrollBehavior {
  const AppScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => palette.glass
      ? const BouncingScrollPhysics()
      : super.getScrollPhysics(context);
  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      palette.glass
          ? child
          : super.buildOverscrollIndicator(context, child, details);
}

/// Plass til fanelinja, som flyter over innholdet i iPhone-temaene.
double bottomInset(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom;

const tabular = [FontFeature.tabularFigures()];
TextStyle get mutedText => TextStyle(color: muted, fontSize: 14);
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
      builder: (c) => palette.glass
          ? GlassAlert(title, body, yes, destructive: destructive)
          : AlertDialog(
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
