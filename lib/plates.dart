import 'data.dart';

/// Skivene som finnes på de fleste treningssentre, tyngst først.
const allPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25, 0.5];

/// Vekt på stanga det går an å velge. 0 betyr at øvelsen ikke bruker stang.
const barWeights = [0.0, 7.0, 10.0, 15.0, 20.0, 25.0];

const _barbell = {
  'kneboy', 'frontboy', 'benk', 'markloft', 'rdl', 'roing', 'hipthrust', //
};

/// Vekten på stanga brukeren har valgt, ellers 20 kg for øvelser med stang.
double barFor(Exercise e) =>
    store.bars[e.id] ??
    (_barbell.contains(e.id) ||
            RegExp(r'(?<!-)\bstang\b').hasMatch(e.name.toLowerCase())
        ? 20
        : 0);

/// Skivene på hver side for [total] kg, og hvor mye som mangler på hver side
/// når det ikke går opp. Null når stanga alene er tyngre.
(List<double>, double)? platesFor(
    double total, double bar, Iterable<double> available) {
  if (total < bar) return null;
  var left = (total - bar) / 2;
  final out = <double>[];
  for (final p in available.toList()..sort((a, b) => b.compareTo(a))) {
    while (left >= p - 1e-6) {
      out.add(p);
      left -= p;
    }
  }
  return (out, left < 1e-6 ? 0 : left);
}

/// «25 + 2 × 10» i stedet for å ramse opp like skiver.
String platesText(List<double> plates) {
  final n = <double, int>{};
  for (final p in plates) {
    n[p] = (n[p] ?? 0) + 1;
  }
  return n.entries
      .map((e) => e.value == 1 ? kgFmt(e.key) : '${e.value} × ${kgFmt(e.key)}')
      .join(' + ');
}
