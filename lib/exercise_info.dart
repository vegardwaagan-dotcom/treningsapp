import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'media.dart';
import 'ui.dart';

String _frame(String id, int n) => 'assets/ex/${id}_$n.webp';

/// Lite bilde av øvelsen. Trykk åpner video og tegninger.
class ExerciseThumb extends StatelessWidget {
  final Exercise ex;
  const ExerciseThumb(this.ex, {super.key});

  @override
  Widget build(BuildContext context) {
    final m = media[ex.id];
    const size = 52.0;
    if (m == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: surface2, borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.fitness_center, color: muted),
      );
    }
    return Semantics(
      button: true,
      label: 'Vis hvordan ${ex.name} gjøres',
      excludeSemantics: true,
      onTap: () => showExercise(context, ex),
      child: GestureDetector(
        onTap: () => showExercise(context, ex),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(_frame(ex.id, m.frames > 1 ? 2 : 1),
              width: size, height: size, cacheWidth: 160, fit: BoxFit.cover),
        ),
      ),
    );
  }
}

void showExercise(BuildContext context, Exercise ex) {
  final m = media[ex.id];
  if (m == null) return;
  FocusScope.of(context).unfocus();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: surface,
    useSafeArea: true,
    builder: (_) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(ex.name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        Text(ex.muscle, style: mutedText),
        const SizedBox(height: 16),
        if (m.wger != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(
                color: surface2,
                child: Image.asset('assets/clip/${ex.id}.webp',
                    fit: BoxFit.cover, semanticLabel: 'Video av ${ex.name}'),
              ),
            ),
          ),
        // Et stillbilde fra videoen trengs ikke under selve videoen.
        if (m.wger == null || m.frames > 1) ...[
          if (m.wger != null) const SizedBox(height: 12),
          _Drawing(ex, m.frames),
        ],
        const SizedBox(height: 12),
        Text(
            [
              if (m.wger != null)
                'Video: Goulart, wger.de/exercise/${m.wger} (CC BY-SA 4.0), klippet og forminsket.',
              if (m.everkinetic)
                'Tegning: Everkinetic (CC BY-SA 4.0), beskåret.',
            ].join('\n'),
            style: const TextStyle(color: muted, fontSize: 12)),
      ]),
    ),
  );
}

/// Veksler mellom stillingene i øvelsen.
class _Drawing extends StatefulWidget {
  final Exercise ex;
  final int frames;
  const _Drawing(this.ex, this.frames);
  @override
  State<_Drawing> createState() => _DrawingState();
}

class _DrawingState extends State<_Drawing> {
  int n = 0;
  Timer? t;

  @override
  void initState() {
    super.initState();
    if (widget.frames > 1) {
      t = Timer.periodic(const Duration(milliseconds: 1100),
          (_) => setState(() => n = (n + 1) % widget.frames));
    }
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            color: Colors.white,
            width: 260,
            height: 260,
            child: Stack(fit: StackFit.expand, children: [
              // Alle ligger klare, så byttet ikke blinker.
              for (var i = 0; i < widget.frames; i++)
                AnimatedOpacity(
                  opacity: i == n ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Image.asset(_frame(widget.ex.id, i + 1),
                      semanticLabel:
                          i == 0 ? 'Tegning av ${widget.ex.name}' : null,
                      excludeFromSemantics: i > 0),
                ),
            ]),
          ),
        ),
      );
}
