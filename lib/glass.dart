import 'dart:math';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoIcons,
        CupertinoPicker,
        CupertinoPickerDefaultSelectionOverlay,
        CupertinoTextThemeData,
        CupertinoTheme,
        CupertinoThemeData;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ui.dart';

ui.FragmentProgram? _program;

/// Laster glasset. Uten støtte på telefonen brukes vanlig uskarphet.
Future<void> loadGlass() async {
  if (!ui.ImageFilter.isShaderFilterSupported) return;
  try {
    _program = await ui.FragmentProgram.fromAsset('shaders/glass.frag');
  } catch (e) {
    debugPrint('Glass: $e');
  }
}

/// En flate av glass. I temaer uten glass er den en vanlig flate.
/// [tint] er hvor mye av bakgrunnen som dekkes: høyere gir lettere lesing.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius, tint;
  const Glass(
      {super.key, required this.child, this.radius = 28, this.tint = .55});

  @override
  Widget build(BuildContext context) {
    final content = Material(type: MaterialType.transparency, child: child);
    final r = BorderRadius.circular(radius);
    if (!palette.glass) {
      return Material(
          color: surface2,
          borderRadius: r,
          clipBehavior: Clip.antiAlias,
          child: child);
    }
    final dark = palette.brightness == Brightness.dark;
    final route = ModalRoute.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: [
        BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .35 : .12),
            blurRadius: 24,
            offset: const Offset(0, 6))
      ]),
      child: _GlassLayer(
        radius: radius,
        tint: (dark ? const Color(0xFF1D1D20) : Colors.white)
            .withValues(alpha: tint),
        rim: dark ? .42 : .75,
        px: MediaQuery.devicePixelRatioOf(context),
        // Glasset må tegnes på nytt når siden eller lista det ligger i,
        // flytter seg.
        moving: Listenable.merge([
          route?.animation,
          route?.secondaryAnimation,
          Scrollable.maybeOf(context)?.position,
        ]),
        child: content,
      ),
    );
  }
}

class _GlassLayer extends SingleChildRenderObjectWidget {
  final double radius, rim, px;
  final Color tint;
  final Listenable moving;
  const _GlassLayer(
      {required this.radius,
      required this.tint,
      required this.rim,
      required this.px,
      required this.moving,
      super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGlass(this);
  @override
  void updateRenderObject(BuildContext context, _RenderGlass r) =>
      r.widget = this;
}

class _RenderGlass extends RenderProxyBox {
  _GlassLayer _w;
  _RenderGlass(this._w);
  final _clip = LayerHandle<ClipRRectLayer>();
  final _backdrop = LayerHandle<BackdropFilterLayer>();

  set widget(_GlassLayer w) {
    if (attached) {
      _w.moving.removeListener(markNeedsPaint);
      w.moving.addListener(markNeedsPaint);
    }
    _w = w;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _w.moving.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _w.moving.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    _backdrop.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  ui.ImageFilter _filter(double radius) {
    final program = _program;
    if (program == null) return ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18);
    final a = localToGlobal(Offset.zero) * _w.px;
    final b = localToGlobal(size.bottomRight(Offset.zero)) * _w.px;
    final scale = size.width == 0 ? 1.0 : (b.dx - a.dx) / size.width;
    final t = _w.tint;
    final values = [
      0.0, 0.0, // størrelsen, settes av Flutter
      a.dx, a.dy, b.dx - a.dx, b.dy - a.dy,
      radius * scale, scale,
      t.r, t.g, t.b, t.a,
      _w.rim,
    ];
    final shader = program.fragmentShader();
    for (final (i, v) in values.indexed) {
      shader.setFloat(i, v);
    }
    return ui.ImageFilter.shader(shader);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final radius = min(_w.radius, size.shortestSide / 2);
    final shape = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(radius));
    _clip.layer = context.pushClipRRect(true, offset, Offset.zero & size, shape,
        (context, offset) {
      final layer = _backdrop.layer ??= BackdropFilterLayer();
      layer.filter = _filter(radius);
      context.pushLayer(layer, (context, offset) {
        if (_program == null) {
          context.canvas
            ..drawRRect(shape.shift(offset), Paint()..color = _w.tint)
            ..drawRRect(
                shape.shift(offset).deflate(.5),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..color = Colors.white.withValues(alpha: _w.rim * .5));
        }
        super.paint(context, offset);
      }, offset);
    }, oldLayer: _clip.layer);
  }
}

/// Rund knapp av glass.
class GlassButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;

  /// Når knappen selv ligger på glass.
  final bool onGlass;
  const GlassButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onPressed,
      this.filled = false,
      this.onGlass = false});
  @override
  Widget build(BuildContext context) {
    final button = IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 22),
        color: filled ? onAccent : ink,
        style: filled || onGlass
            ? IconButton.styleFrom(
                backgroundColor:
                    filled ? accent : muted.withValues(alpha: .24))
            : null,
        onPressed: onPressed);
    return filled || onGlass || !palette.glass
        ? button
        : SizedBox.square(
            dimension: 48,
            child: Padding(
                padding: const EdgeInsets.all(2),
                child: Glass(radius: 22, child: button)));
  }
}

/// Flytende fanelinje. Trykk, eller dra fingeren bortover.
class GlassTabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  final List<(IconData, String)> tabs;
  const GlassTabBar(
      {super.key,
      required this.index,
      required this.onChanged,
      required this.tabs});

  void _go(int i) {
    if (i == index) return;
    HapticFeedback.selectionClick();
    onChanged(i);
  }

  @override
  Widget build(BuildContext context) {
    final dark = palette.brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          12, 8, 12, max(12, MediaQuery.viewPaddingOf(context).bottom)),
      child: Glass(
        radius: 31,
        child: SizedBox(
          height: 62,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth / tabs.length;
              return GestureDetector(
                onHorizontalDragUpdate: (d) => _go(
                    (d.localPosition.dx / w).floor().clamp(0, tabs.length - 1)),
                child: Stack(children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 420),
                    curve: const Cubic(.3, 1.35, .5, 1),
                    left: w * index,
                    top: 0,
                    bottom: 0,
                    width: w,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: (dark ? Colors.white : Colors.black)
                            .withValues(alpha: dark ? .15 : .08),
                        borderRadius: BorderRadius.circular(27),
                      ),
                    ),
                  ),
                  Row(children: [
                    for (final (i, (icon, label)) in tabs.indexed)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == index,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _go(i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon,
                                    size: 24, color: i == index ? accent : ink),
                                const SizedBox(height: 3),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(label,
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: i == index ? accent : ink)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ]),
                ]),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class GlassAlert extends StatelessWidget {
  final String title, body, yes;
  final bool destructive;
  const GlassAlert(this.title, this.body, this.yes,
      {super.key, this.destructive = false});
  @override
  Widget build(BuildContext context) {
    Widget button(String text, bool value, Color back, Color front) => Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: back,
                foregroundColor: front,
                padding: const EdgeInsets.symmetric(horizontal: 10)),
            onPressed: () => Navigator.pop(context, value),
            child: Text(text, textAlign: TextAlign.center),
          ),
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Glass(
            radius: 34,
            tint: .78,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Text(body, style: const TextStyle(fontSize: 17)),
                          ]),
                    ),
                    Row(children: [
                      button('Avbryt', false, muted.withValues(alpha: .28), ink),
                      const SizedBox(width: 8),
                      button(yes, true, destructive ? danger : accent,
                          Colors.white),
                    ]),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ett valg i en [MenuButton].
class MenuChoice {
  final String text;
  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;
  const MenuChoice(this.text, this.icon, this.onTap,
      {this.destructive = false});
}

/// Knapp med en meny som vokser ut fra knappen, som på iPhone.
class MenuButton extends StatelessWidget {
  final String tooltip;
  final List<MenuChoice> items;
  const MenuButton({super.key, required this.tooltip, required this.items});

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final box = context.findRenderObject()! as RenderBox;
    final screen = MediaQuery.sizeOf(context);
    final at = box.localToGlobal(Offset.zero) & box.size;
    final height = items.length * 48.0 + 12;
    // Åpnes oppover når det ikke er plass under.
    final up = at.bottom + height + 24 > screen.height;
    final picked = await showGeneralDialog<MenuChoice>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Lukk menyen',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (c, _, _) => Stack(children: [
        Positioned(
          right: max(8, screen.width - at.right),
          top: up ? null : at.top,
          bottom: up ? screen.height - at.bottom : null,
          width: 260,
          child: Glass(
            radius: 26,
            tint: .7,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final i in items)
                  InkWell(
                    onTap: () => Navigator.pop(c, i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(children: [
                          Icon(i.icon,
                              size: 20, color: i.destructive ? danger : ink),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Text(i.text,
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: i.destructive ? danger : ink))),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ]),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: const Interval(0, .5)),
        child: ScaleTransition(
          alignment: Alignment(1 - 2 * max(0, screen.width - at.center.dx) / screen.width,
              2 * at.center.dy / screen.height - 1),
          scale: CurvedAnimation(
              parent: a,
              curve: Curves.easeOutBack,
              reverseCurve: Curves.easeIn),
          child: child,
        ),
      ),
    );
    picked?.onTap();
  }

  @override
  Widget build(BuildContext context) => Builder(
      builder: (context) => GlassButton(
          icon: CupertinoIcons.ellipsis,
          tooltip: tooltip,
          onPressed: () => _open(context)));
}

/// Ark nederst på skjermen med avbryt, tittel og ferdig øverst.
Future<T?> _wheelSheet<T>(BuildContext context, String title,
    T Function() result, Widget wheel) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: Colors.black38,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Glass(
          radius: 34,
          tint: .74,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                GlassButton(
                    icon: CupertinoIcons.xmark,
                    tooltip: 'Avbryt',
                    onGlass: true,
                    onPressed: () => Navigator.pop(c)),
                Expanded(
                    child: Text(title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w600))),
                GlassButton(
                    icon: CupertinoIcons.checkmark,
                    tooltip: 'Ferdig',
                    filled: true,
                    onPressed: () => Navigator.pop(c, result())),
              ]),
              const SizedBox(height: 8),
              SizedBox(height: 220, child: wheel),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// iPhone-hjul. Gir null når brukeren avbryter; ellers en liste med ett valg,
/// siden selve valget også kan være null.
Future<List<T>?> pickWheel<T>(
    BuildContext context, String title, Map<T, String> options, T value) {
  final keys = options.keys.toList();
  var i = max(0, keys.indexOf(value));
  return _wheelSheet(
    context,
    title,
    () => [keys[i]],
    CupertinoPicker(
      scrollController: FixedExtentScrollController(initialItem: i),
      itemExtent: 38,
      diameterRatio: 1.1,
      squeeze: 1.2,
      useMagnifier: true,
      magnification: 1.12,
      selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
          background: muted.withValues(alpha: .2)),
      onSelectedItemChanged: (n) {
        i = n;
        HapticFeedback.selectionClick();
      },
      children: [
        for (final text in options.values)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 20,
                      color: ink,
                      fontFamily: palette.glass ? 'Inter' : null)),
            ),
          ),
      ],
    ),
  );
}

/// Klokkeslett på hjul, med 24 timer.
Future<DateTime?> pickTime(BuildContext context, String title, DateTime value) {
  var time = value;
  return _wheelSheet(
    context,
    title,
    () => time,
    CupertinoTheme(
      data: CupertinoThemeData(
          brightness: palette.brightness,
          textTheme: CupertinoTextThemeData(
              dateTimePickerTextStyle: TextStyle(
                  fontSize: 21,
                  color: ink,
                  fontFamily: palette.glass ? 'Inter' : null))),
      child: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        use24hFormat: true,
        initialDateTime: value,
        onDateTimeChanged: (t) => time = t,
      ),
    ),
  );
}

/// Rad som viser et valg og åpner hjulet. [inCard] når den ligger i en flate.
class WheelField<T> extends StatelessWidget {
  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool inCard;
  const WheelField(
      {super.key,
      required this.label,
      required this.options,
      required this.value,
      required this.onChanged,
      this.inCard = false});

  Future<void> _open(BuildContext context) async {
    final picked = await pickWheel(context, label, options, value);
    if (picked != null && picked.first != value && context.mounted) {
      onChanged(picked.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = InkWell(
      onTap: () => _open(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: inCard ? 0 : 16),
          child: Row(children: [
            Text(label, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 16),
            Expanded(
                child: Text(options[value] ?? '',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, color: accent))),
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_up_chevron_down,
                size: 15, color: muted),
          ]),
        ),
      ),
    );
    return Semantics(
      button: true,
      child: inCard
          ? Material(type: MaterialType.transparency, child: row)
          : Tile(child: row),
    );
  }
}
