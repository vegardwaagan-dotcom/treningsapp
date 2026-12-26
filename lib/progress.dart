import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'glass.dart';
import 'lift.dart';
import 'ui.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});
  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  String? sel;

  Future<void> _reset() async {
    if (await confirm(
        context,
        'Nullstille framgangen?',
        'Grafer og rekorder starter på nytt fra neste økt. Øktene blir liggende i historikken.',
        'Nullstill',
        destructive: true)) {
      store.resetProgress();
    }
  }

  Widget _undo() => TextButton.icon(
      onPressed: () => store.resetProgress(undo: true),
      icon: const Icon(CupertinoIcons.arrow_uturn_left, size: 18),
      label: const Text('Angre nullstilling'));

  @override
  Widget build(BuildContext context) {
    StoreScope.watch(context);
    final count = <String, int>{};
    final tracked = store.tracked;
    final hidden = tracked.length < store.history.length;
    for (final w in tracked) {
      for (final e in w.exs) {
        count[e.exId] = (count[e.exId] ?? 0) + 1;
      }
    }
    if (count.isEmpty) {
      return Column(children: [
        const Expanded(
            child: Empty(Icons.show_chart,
                'Fullfør en økt, så ser du framgangen din her.')),
        if (hidden)
          Padding(
              padding: EdgeInsets.only(bottom: 16 + bottomInset(context)),
              child: _undo()),
      ]);
    }
    final ids = count.keys.toList()
      ..sort((a, b) => count[b]!.compareTo(count[a]!));
    final id = ids.contains(sel) ? sel! : ids.first;
    final ex = store.ex(id);
    final pts = store.series(id);
    final unit = ex.kind == Kind.vekt ? 'kg' : ex.unit;
    final best = store.best(id);
    final diff = pts.last.$2 - pts.first.$2;

    final now = weekStart(DateTime.now());
    final weeks = [
      for (var i = 7; i >= 0; i--) DateTime(now.year, now.month, now.day - 7 * i)
    ];
    final vols = [
      for (final m in weeks)
        (
          m,
          tracked
              .where((w) => weekStart(w.start) == m)
              .fold(0.0, (a, w) => a + w.volume)
        )
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset(context)),
      children: [
        WheelField(
            label: 'Øvelse',
            options: {for (final i in ids) i: store.ex(i).name},
            value: id,
            onChanged: (v) => setState(() => sel = v)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
        Text(
            switch (ex.kind) {
              Kind.vekt => 'Beste estimerte 1RM',
              Kind.kropp => 'Flest reps i ett sett',
              Kind.tid => 'Lengste sett',
            },
            style: mutedText),
        Text('${num1(best)} $unit',
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
        if (pts.length > 1)
          Text(
              '${diff >= 0 ? '+' : '−'}${num1(diff.abs())} $unit siden ${shortDate(pts.first.$1)}',
              style: TextStyle(color: diff > 0 ? good : muted, fontSize: 16)),
        const SizedBox(height: 16),
        if (pts.length > 1)
          Chart(points: pts, unit: unit, key: ValueKey(id))
        else
          Text('Grafen kommer når du har gjort øvelsen to ganger.',
              style: mutedText),
        if (ex.kind == Kind.vekt)
          Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
                '1RM er det meste du trolig klarer én gang, regnet ut fra kg og reps.',
                style: TextStyle(color: muted, fontSize: 15)),
          ),
                ]),
          ),
        ),
        if (vols.any((v) => v.$2 > 0)) ...[
          const Heading('Kilo løftet per uke'),
          Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Chart(points: vols, unit: 'kg', bars: true)),
          ),
        ],
        if (store.rounds.isNotEmpty) ...[
          const Heading('Runder med RYP'),
          Group(children: [
            for (final r in store.rounds.reversed)
              ListTile(
                  title: Text('Runde ${r.round}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${r.title}, ${shortDate(r.ended)} ${r.ended.year}',
                      style: mutedText),
                  trailing: Icon(CupertinoIcons.chevron_forward,
                      size: 16, color: muted),
                  onTap: () => openRound(context, r)),
          ]),
        ],
        const SizedBox(height: 16),
        TextButton.icon(
            onPressed: _reset,
            icon: const Icon(CupertinoIcons.arrow_counterclockwise, size: 18),
            label: const Text('Nullstill framgangen')),
        if (hidden) _undo(),
      ],
    );
  }
}

/// Linje over tid eller søyler per uke. Trykk eller dra for å lese av verdier.
class Chart extends StatefulWidget {
  final List<(DateTime, double)> points;
  final String unit;
  final bool bars;

  /// Minste trinn på aksen.
  final double minStep;

  /// Egen tekst for verdien og for søylens dato.
  final String Function(double)? format;
  final String Function(DateTime)? barLabel;
  const Chart(
      {super.key,
      required this.points,
      required this.unit,
      this.bars = false,
      this.minStep = 1,
      this.format,
      this.barLabel});
  @override
  State<Chart> createState() => _ChartState();
}

class _ChartState extends State<Chart> {
  int? hit;

  void _touch(double x, double width) {
    final g = _Geo(widget.points, widget.bars, Size(width, 200), widget.minStep);
    var b = 0;
    for (var i = 1; i < widget.points.length; i++) {
      if ((g.x(i) - x).abs() < (g.x(b) - x).abs()) b = i;
    }
    if (b != hit) setState(() => hit = b);
  }

  @override
  Widget build(BuildContext context) {
    final i = min(hit ?? widget.points.length - 1, widget.points.length - 1);
    final p = widget.points[i];
    final v = widget.unit == 'kg' && widget.bars ? thousands(p.$2) : num1(p.$2);
    final date = widget.bars && widget.barLabel != null
        ? widget.barLabel!(p.$1)
        : '${widget.bars ? 'Uka fra ' : ''}${_date(widget.points, p.$1)}';
    final label =
        '$date: ${widget.format?.call(p.$2) ?? '$v ${widget.unit}'}'.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(
              fontWeight: FontWeight.w600, fontFeatures: tabular)),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (_, c) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _touch(d.localPosition.dx, c.maxWidth),
          onHorizontalDragUpdate: (d) => _touch(d.localPosition.dx, c.maxWidth),
          child: Semantics(
            label: 'Graf. $label',
            child: CustomPaint(
                size: Size(c.maxWidth, 200),
                painter: _Painter(widget.points, widget.bars, i, widget.minStep)),
          ),
        ),
      ),
    ]);
  }
}

/// Tar med årstallet når grafen går over lang tid.
String _date(List<(DateTime, double)> p, DateTime d) =>
    p.last.$1.difference(p.first.$1).inDays > 330
        ? '${shortDate(d)} ${d.year}'
        : shortDate(d);

class _Geo {
  final List<(DateTime, double)> p;
  final bool bars;
  final Size size;
  late final double lo, hi, step;
  static const left = 48.0, bottom = 24.0, top = 8.0, right = 12.0;

  _Geo(this.p, this.bars, this.size, double minStep) {
    final vs = p.map((e) => e.$2);
    final mx = vs.reduce(max), mn = bars ? 0.0 : vs.reduce(min);
    final span = max(mx - mn, bars ? 1.0 : 4.0 * minStep);
    // Runde aksetrinn: 1, 2 eller 5 ganger en tierpotens.
    final raw = span / 3;
    final mag = pow(10, (log(raw) / ln10).floor()).toDouble();
    final f = raw / mag;
    step = max((f <= 1 ? 1 : f <= 2 ? 2 : f <= 5 ? 5 : 10) * mag, minStep);
    lo = (mn / step).floor() * step;
    final h = (mx / step).ceil() * step;
    hi = h > lo ? h : lo + step;
  }

  double get w => size.width - left - right;
  double x(int i) {
    if (bars) return left + w * (i + .5) / p.length;
    final a = p.first.$1, t = p.last.$1.difference(a).inMinutes;
    if (t <= 0) return left + w * i / max(p.length - 1, 1);
    return left + w * p[i].$1.difference(a).inMinutes / t;
  }

  double y(double v) =>
      top + (size.height - top - bottom) * (1 - (v - lo) / (hi - lo));
}

class _Painter extends CustomPainter {
  final List<(DateTime, double)> p;
  final bool bars;
  final int hit;
  final double minStep;
  _Painter(this.p, this.bars, this.hit, this.minStep);

  @override
  void paint(Canvas canvas, Size size) {
    final g = _Geo(p, bars, size, minStep);
    void text(String s, Offset at, {double align = 0}) {
      final t = TextPainter(
          text: TextSpan(
              text: s, style: TextStyle(color: muted, fontSize: 14)),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(canvas, at - Offset(t.width * align, 0));
    }

    final grid = Paint()
      ..color = palette.line
      ..strokeWidth = 1;
    for (var v = g.lo; v <= g.hi + g.step / 2; v += g.step) {
      canvas.drawLine(Offset(_Geo.left, g.y(v)),
          Offset(size.width - _Geo.right, g.y(v)), grid);
      text(minStep < 1 ? num1(v) : thousands(v), Offset(_Geo.left - 8, g.y(v) - 8), align: 1);
    }

    final ty = size.height - _Geo.bottom + 7;
    if (bars) {
      // Høyst fem datoer, så de ikke går over i hverandre.
      for (var i = p.length - 1; i >= 0; i -= max(2, (p.length / 5).ceil())) {
        text(shortDate(p[i].$1), Offset(g.x(i), ty), align: .5);
      }
      final slot = g.w / p.length;
      final bw = min(slot - min(6, slot * .3), 28.0);
      for (var i = 0; i < p.length; i++) {
        if (p[i].$2 <= 0) continue;
        canvas.drawRRect(
            RRect.fromRectAndCorners(
                Rect.fromLTRB(g.x(i) - bw / 2, g.y(p[i].$2), g.x(i) + bw / 2,
                    g.y(0)),
                topLeft: const Radius.circular(4),
                topRight: const Radius.circular(4)),
            Paint()..color = i == hit ? accent : palette.bar);
      }
      return;
    }

    text(_date(p, p.first.$1), Offset(_Geo.left, ty));
    text(_date(p, p.last.$1), Offset(size.width - _Geo.right, ty), align: 1);
    final hx = g.x(hit);
    canvas.drawLine(Offset(hx, _Geo.top),
        Offset(hx, size.height - _Geo.bottom), Paint()..color = muted);
    final path = Path()..moveTo(g.x(0), g.y(p[0].$2));
    for (var i = 1; i < p.length; i++) {
      path.lineTo(g.x(i), g.y(p[i].$2));
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2);
    final o = Offset(hx, g.y(p[hit].$2));
    canvas.drawCircle(o, 7, Paint()..color = surface);
    canvas.drawCircle(o, 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_Painter o) => o.p != p || o.hit != hit;
}
