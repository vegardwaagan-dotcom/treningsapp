import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';

import 'trip.dart';
import 'ui.dart';

/// Streken på kartet. Fargene skal skille seg fra veier og vann, og den raske
/// er også tykkere, så man ikke trenger å skille fargene.
const slowLine = Color(0xFF1B3FC4), fastLine = Color(0xFFE4006A);

/// Av i tester, som ikke har nett.
@visibleForTesting
bool showTiles = true;

// Hvert kart må ha sin egen: kartet lukker den når det forsvinner. Hurtiglageret
// er felles.
TileProvider _newTiles() => NetworkTileProvider(
    headers: {'User-Agent': 'trip-map/1.0'},
    silenceExceptions: true,
    // Kartet endrer seg sjelden, og det man har sett, virker uten dekning.
    cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
        maxCacheSize: 200000000, overrideFreshAge: const Duration(days: 60)));

/// Kartet med ruten. [follow] holder siste punkt i midten.
class TripMap extends StatefulWidget {
  final List<TripPoint> points;
  final List<Fast> fast;
  final (double, double)? near;
  final bool follow, still;
  const TripMap(this.points,
      {super.key,
      this.fast = const [],
      this.near,
      this.follow = false,
      this.still = false});
  @override
  State<TripMap> createState() => _TripMapState();
}

class _TripMapState extends State<TripMap> {
  final map = MapController();
  late final _tiles = _newTiles();
  bool ready = false;

  /// Slutter å følge når man flytter kartet selv.
  late bool following = widget.follow;
  LatLng? shown;

  LatLng? get _here => switch (widget.points.lastOrNull) {
        final p? => LatLng(p.lat, p.lon),
        _ => switch (widget.near) {
            (final a, final b) => LatLng(a, b),
            _ => null,
          },
      };

  @override
  void didUpdateWidget(TripMap old) {
    super.didUpdateWidget(old);
    if (following) _center();
  }

  void _center() {
    final h = _here;
    if (!ready || h == null || h == shown) return;
    final first = shown == null;
    shown = h;
    // Etter tegning, for kartet kan ikke flyttes mens det bygges.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) map.move(h, first ? 16 : map.camera.zoom);
    });
  }

  void _zoom(double by) => map.move(
      map.camera.center, (map.camera.zoom + by).clamp(4, 18).toDouble());

  CameraFit? get _fit {
    if (widget.follow || widget.points.length < 2) return null;
    return CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(
            [for (final p in widget.points) LatLng(p.lat, p.lon)]),
        padding: const EdgeInsets.all(36),
        maxZoom: 17);
  }

  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.points;
    final lines = <Polyline>[];
    void line(int a, int b, Color c, double w) {
      if (b <= a) return;
      lines.add(Polyline(
          points: [for (var i = a; i <= b; i++) LatLng(p[i].lat, p[i].lon)],
          color: c,
          strokeWidth: w,
          borderColor: Colors.white,
          borderStrokeWidth: 2.5));
    }

    for (var i = 0, a = 0; i < p.length; i++) {
      if (i + 1 == p.length || p[i + 1].gap) {
        line(a, i, slowLine, 5);
        a = i + 1;
      }
    }
    for (final f in widget.fast) {
      line(f.from, f.to, fastLine, 8);
    }
    Marker dot(LatLng at, Color c, double size, [IconData? icon]) => Marker(
        point: at,
        width: size,
        height: size,
        child: DecoratedBox(
            decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 5)
                ]),
            child: icon == null
                ? null
                : Icon(icon, size: size * .55, color: Colors.white)));
    final here = _here;
    return Stack(children: [
      Positioned.fill(
        child: FlutterMap(
          mapController: map,
          options: MapOptions(
            initialCenter: here ?? const LatLng(64.5, 13),
            initialZoom: here == null ? 4 : 16,
            initialCameraFit: _fit,
            minZoom: 4,
            maxZoom: 18,
            backgroundColor: const Color(0xFFE3E6E1),
            interactionOptions: InteractionOptions(
                // Uten dreiing, så nord alltid er opp.
                flags: widget.still
                    ? InteractiveFlag.none
                    : InteractiveFlag.all & ~InteractiveFlag.rotate),
            onMapReady: () {
              ready = true;
              shown = here;
            },
            onPositionChanged: (_, byHand) {
              if (byHand && following) setState(() => following = false);
            },
          ),
          children: [
            if (showTiles)
              TileLayer(
                  urlTemplate:
                      'https://cache.kartverket.no/v1/wmts/1.0.0/topo/default/webmercator/{z}/{y}/{x}.png',
                  maxNativeZoom: 18,
                  tileProvider: _tiles),
            PolylineLayer(polylines: lines),
            MarkerLayer(markers: [
              if (p.isNotEmpty)
                dot(LatLng(p.first.lat, p.first.lon), const Color(0xFF1C7A33),
                    26, Icons.play_arrow_rounded),
              if (here != null && widget.follow)
                dot(here, slowLine, 26)
              else if (p.length > 1)
                dot(here!, Colors.black, 26, Icons.flag_rounded),
            ]),
          ],
        ),
      ),
      Positioned(
        left: 0,
        bottom: 0,
        child: Container(
            color: Colors.white.withValues(alpha: .85),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: const Text('© Kartverket',
                textScaler: TextScaler.noScaling,
                style: TextStyle(color: Colors.black, fontSize: 12))),
      ),
      if (!widget.still)
        Positioned(
          right: 12,
          top: 12,
          child: Column(children: [
            _button(CupertinoIcons.plus, 'Zoom inn', () => _zoom(1)),
            const SizedBox(height: 10),
            _button(CupertinoIcons.minus, 'Zoom ut', () => _zoom(-1)),
            if (widget.follow && !following) ...[
              const SizedBox(height: 10),
              _button(CupertinoIcons.location_fill, 'Vis hvor jeg er', () {
                setState(() => following = true);
                shown = null;
                _center();
              }),
            ],
          ]),
        ),
    ]);
  }

  Widget _button(IconData icon, String tip, VoidCallback onTap) => Material(
      color: surface,
      elevation: 5,
      shape: const CircleBorder(),
      child: IconButton(
          tooltip: tip,
          constraints: const BoxConstraints.tightFor(width: 52, height: 52),
          icon: Icon(icon, size: 25, color: ink),
          onPressed: onTap));
}

/// Forklarer fargene. Vises bare når det er raske deler.
class TripLegend extends StatelessWidget {
  const TripLegend({super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 22, runSpacing: 6, children: [
        for (final (c, h, text) in const [
          (slowLine, 5.0, 'Rolig'),
          (fastLine, 9.0, 'Høyere fart')
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 34,
                height: h + 4,
                decoration: BoxDecoration(
                    color: c,
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(8))),
            const SizedBox(width: 8),
            Text(text,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600)),
          ]),
      ]);
}
