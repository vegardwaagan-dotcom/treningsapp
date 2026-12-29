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
  // Mørk blågrå i stedet for svart, så skyggene under flisene synes.
  glass(
      'Liquid Glass',
      Palette(
          glass: true,
          bg: Color(0xFF1D212A),
          surface: Color(0xFF303643),
          surface2: Color(0xFF444B5A),
          accent: Color(0xFF6ABEFF),
          onAccent: Color(0xFF00101F),
          ink: Color(0xFFFFFFFF),
          muted: Color(0xFFD6DAE3),
          good: Color(0xFF46DC6C),
          danger: Color(0xFFFF9896),
          selected: Color(0xFF124A7D),
          outline: Color(0xFF727989),
          line: Color(0xFF596071),
          bar: Color(0xFF0B5C9E))),
  glassLight(
      'Liquid Glass, lys',
      Palette(
          glass: true,
          brightness: Brightness.light,
          bg: Color(0xFFE8ECF4),
          surface: Color(0xFFFFFFFF),
          surface2: Color(0xFFDFE4ED),
          accent: Color(0xFF0062C8),
          onAccent: Color(0xFFFFFFFF),
          ink: Color(0xFF000000),
          muted: Color(0xFF4A4A4F),
          good: Color(0xFF1C7A33),
          danger: Color(0xFFD70015),
          selected: Color(0xFFCCE7FF),
          outline: Color(0xFFC6C6C8),
          line: Color(0xFFBDBDC4),
          bar: Color(0xFF8CC8FF))),
  original(
      'Varm mørk',
      Palette(
          bg: Color(0xFF211E1A),
          surface: Color(0xFF36322C),
          surface2: Color(0xFF4A453D),
          accent: Color(0xFFFF9161),
          onAccent: Color(0xFF1A0D06),
          ink: Color(0xFFF4F1EC),
          muted: Color(0xFFD5D0C6),
          good: Color(0xFF63CB90),
          danger: Color(0xFFFF8A80),
          selected: Color(0xFF4A2A1B),
          outline: Color(0xFF6B665D),
          line: Color(0xFF504B43),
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

/// Tekststørrelsen i appen, i tillegg til den som er valgt på telefonen.
enum TextSize {
  normal('Vanlig', 1),
  large('Stor', 1.15),
  huge('Ekstra stor', 1.3);

  final String label;
  final double factor;
  const TextSize(this.label, this.factor);

  static TextSize get current =>
      values.asNameMap()[store.textSize] ?? TextSize.normal;

  /// Til sammen stopper det på 1,6, så knapper og tall får plass.
  TextScaler apply(TextScaler system) {
    if (this == normal) return system;
    final s = system.scale(16) / 16;
    return TextScaler.linear(s >= 1.6 ? s : (s * factor).clamp(1, 1.6));
  }
}

/// Ikonene i statuslinja må synes mot bakgrunnen.
SystemUiOverlayStyle get systemBars =>
    (palette.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent);

ThemeData buildTheme(Palette p) {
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
    textTheme: const TextTheme(
        bodyLarge: TextStyle(fontSize: 17),
        bodyMedium: TextStyle(fontSize: 16),
        labelLarge: TextStyle(fontSize: 16)),
    listTileTheme: ListTileThemeData(
        titleTextStyle: TextStyle(
            fontFamily: p.glass ? 'Inter' : null, fontSize: 17, color: p.ink)),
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
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(p.glass ? 26 : 20)),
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
                fontSize: 17,
                fontWeight: FontWeight.w700)).copyWith(
            elevation: WidgetStateProperty.resolveWith((s) =>
                s.contains(WidgetState.disabled)
                    ? 0
                    : s.contains(WidgetState.pressed)
                        ? 1
                        : 6),
            shadowColor: WidgetStatePropertyAll(
                Color.lerp(p.accent, Colors.black, .55)))),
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
TextStyle get mutedText =>
    TextStyle(color: muted, fontSize: 16, height: 1.35);
const titleText = TextStyle(fontSize: 20, fontWeight: FontWeight.w600);

class Heading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const Heading(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 10),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.3))),
          ?trailing,
        ]),
      );
}

/// En flis: en flate som løfter seg fra bakgrunnen med en myk skygge under og
/// lys i overkanten. Alt innhold i appen ligger på slike.
class Tile extends StatelessWidget {
  final Widget child;

  /// Egen farge gir også skyggen et skjær av den.
  final Color? color;
  final bool selected;
  const Tile({super.key, required this.child, this.color, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final dark = palette.brightness == Brightness.dark;
    final radius = BorderRadius.circular(palette.glass ? 26 : 20);
    final back = color ?? surface;
    final glow = selected || back == accent;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: [
          // En myk skygge langt ned og en tett rett under kanten.
          BoxShadow(
              color: glow
                  ? accent.withValues(alpha: dark ? .32 : .28)
                  : dark
                      ? Colors.black.withValues(alpha: .70)
                      : const Color(0xFF2B3F63).withValues(alpha: .30),
              blurRadius: 20,
              spreadRadius: -3,
              offset: const Offset(0, 11)),
          BoxShadow(
              color: dark
                  ? Colors.black.withValues(alpha: .45)
                  : const Color(0xFF2B3F63).withValues(alpha: .14),
              blurRadius: 4,
              offset: const Offset(0, 2)),
        ]),
        child: Material(
          color: back,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: selected
                  ? BorderSide(color: accent, width: 2.5)
                  : BorderSide(
                      color: Colors.white.withValues(alpha: dark ? .10 : .9))),
          child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                  Colors.white.withValues(alpha: dark ? .055 : 0),
                  Colors.white.withValues(alpha: 0),
                ])),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Ring som fylles, med plass til et tall i midten.
class Ring extends StatelessWidget {
  final double value, size, width;
  final Color color;
  final Widget child;
  const Ring(
      {super.key,
      required this.value,
      required this.color,
      required this.child,
      this.size = 76,
      this.width = 9});
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(fit: StackFit.expand, children: [
          Grow(
              value,
              (v) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: width,
                  strokeAlign: BorderSide.strokeAlignInside,
                  strokeCap: StrokeCap.round,
                  color: color,
                  backgroundColor: surface2)),
          Padding(
              padding: EdgeInsets.all(width + 4),
              child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: child))),
        ]),
      );
}

/// Lar en verdi mellom 0 og 1 vokse fram. Følger valget om mindre bevegelse.
class Grow extends StatelessWidget {
  final double value;
  final Widget Function(double) builder;
  const Grow(this.value, this.builder, {super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
      tween: Tween<double>(
          begin: 0, end: value.isFinite ? value.clamp(0, 1).toDouble() : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => builder(v));
}

/// Et skjær av [color] øverst på siden, som går over i bakgrunnen.
class Glow extends StatelessWidget {
  final Color color;
  final Widget child;
  const Glow({super.key, required this.color, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, .42],
              colors: [
            Color.lerp(bg, color,
                palette.brightness == Brightness.dark ? .30 : .22)!,
            bg,
          ])),
      child: child);
}

/// Stor tittel øverst i en fane.
class PageTitle extends StatelessWidget {
  final String text;
  final String? over;
  final Widget? trailing;
  const PageTitle(this.text, {super.key, this.over, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (over case final o?) Text(o, style: mutedText),
                Text(text,
                    style: const TextStyle(
                        fontSize: 36,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.8)),
              ]),
            ),
            ?trailing,
          ]),
        ),
      );
}

/// Hver del av appen har sin farge, så den er lett å kjenne igjen.
abstract final class Area {
  static const training = Color(0xFFF2703A);
  static const food = Color(0xFF2BA84A);
  static const drink = Color(0xFF1E8FE1);
  static const fasting = Color(0xFF8A63E8);
  static const weight = Color(0xFFDB4C7F);
  static const other = Color(0xFF7D7D85);
}

/// Hvitt ikon på en farget, avrundet flate.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  const IconTile(this.icon, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(color, Colors.white, .12)!,
                  Color.lerp(color, Colors.black, .18)!,
                ]),
            boxShadow: [
              BoxShadow(
                  color: color.withValues(alpha: .40),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
            ],
            borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 23, color: Colors.white),
      );
}

/// Rader samlet i én flate med tynne streker mellom.
class Group extends StatelessWidget {
  final List<Widget> children;
  final double indent;
  const Group({super.key, required this.children, this.indent = 16});
  @override
  Widget build(BuildContext context) => Tile(
        child: Column(children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) Divider(height: 1, indent: indent),
            c,
          ],
        ]),
      );
}

/// Strek under en rad i en lang liste, så blikket holder seg på rett linje.
ShapeBorder get rowLine =>
    Border(bottom: BorderSide(color: palette.line, width: 1));

/// Vises der det ikke er noe innhold ennå.
class Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  const Empty(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: muted),
            const SizedBox(height: 16),
            Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 16)),
          ]),
        ),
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

const _tileLabel = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

/// Ett tall fra en del av appen.
class StatTile extends StatefulWidget {
  final IconData icon;
  final Color color;
  final String label, value, detail;
  final double? progress;

  /// Pil til høyre. Uten den får lange navn bedre plass.
  final bool arrow;
  final VoidCallback onTap;
  const StatTile(
      {super.key,
      required this.icon,
      required this.color,
      required this.label,
      required this.value,
      required this.detail,
      this.progress,
      this.arrow = true,
      required this.onTap});
  @override
  State<StatTile> createState() => _StatTileState();
}

class _StatTileState extends State<StatTile> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final StatTile(:icon, :color, :label, :value, :detail, :progress) = widget;
    return Semantics(
      button: true,
      child: AnimatedScale(
        scale: down ? .96 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Tile(
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => down = v),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconTile(icon, color),
                  const Spacer(),
                  if (widget.arrow)
                    Icon(CupertinoIcons.chevron_forward,
                        size: 18, color: muted),
                ]),
                const SizedBox(height: 12),
                // Ett langt ord krympes i stedet for å deles.
                label.contains(' ')
                    ? Text(label, style: _tileLabel)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, style: _tileLabel)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.6,
                          fontFeatures: tabular)),
                ),
                const SizedBox(height: 2),
                Text(detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 16)),
                if (progress != null) ...[
                  const SizedBox(height: 12),
                  Grow(
                      progress,
                      (v) => LinearProgressIndicator(
                          value: v,
                          color: Color.lerp(color, Colors.white,
                              palette.brightness == Brightness.dark ? .25 : 0),
                          backgroundColor: surface2,
                          minHeight: 9,
                          borderRadius: BorderRadius.circular(5))),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
