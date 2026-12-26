/// Release YOUR Potential fra Tech Nutrition: seks uker med tre økter, så en
/// hvileuke. Sett, reps og andel av 10-repsvekten følger tabellene i heftet
/// (utgavene fra 2005 og 2010). Trening for Idrett følger heftet fra 2011.
library;

/// Sett per fase (15, 10 og 5 reps) for en øvelse.
class RypRow {
  final String exId, muscle;
  final List<int> sets;

  /// Droppsett etter siste sett i fasen med 5 reps.
  final bool drop;

  /// Egne oppvarmingssett når vektene blir tunge.
  final bool warm;
  const RypRow(this.exId, this.muscle, this.sets,
      {this.drop = false, this.warm = false});
}

const _base = [
  RypRow('kneboy', 'Bein', [2, 2, 2], drop: true, warm: true),
  RypRow('rdl', 'Rygg', [1, 1, 1]),
  RypRow('skrabenk', 'Bryst', [2, 3, 3], drop: true, warm: true),
  RypRow('nedtrekk', 'Rygg', [1, 2, 2], warm: true),
  RypRow('roing', 'Rygg', [1, 1, 1], drop: true),
  RypRow('arnold', 'Skuldre', [2, 2, 2]),
  RypRow('bicepscurl', 'Armer', [1, 2, 2]),
  RypRow('triceps', 'Armer', [1, 2, 2]),
];

const _mass = [
  RypRow('kneboy', 'Bein', [2, 3, 4], drop: true, warm: true),
  RypRow('skrabenk', 'Bryst', [2, 3, 4], drop: true, warm: true),
  RypRow('roing', 'Rygg', [2, 3, 4], drop: true, warm: true),
  RypRow('arnold', 'Skuldre', [2, 3, 4], drop: true),
];

const _sport = [
  RypRow('kneboy', 'Bein', [4, 4, 4]),
  RypRow('benk', 'Bryst', [4, 4, 4]),
  RypRow('roing', 'Rygg', [4, 4, 4]),
  RypRow('arnold', 'Skuldre', [4, 4, 4]),
];

enum Ryp {
  grunn(
      'Grunnprogrammet',
      'Styrke, muskler og kondisjon. Her bør alle begynne.',
      'Avslutt hver økt med 20–30 minutter rolig kondisjon.',
      _base,
      [65, 70, 75, 80, 85, 90, 95, 100, 105, 100, 105, 110, 115, 120, 125, 130, 135, 140]),
  ekstrem(
      'Ekstrem Muskelvekst',
      'Færre øvelser, flere sett og raskere økning.',
      'Kondisjon er valgfritt: 20 minutter i moderat tempo, opptil 3 ganger i uka.',
      _mass,
      [70, 75, 80, 85, 90, 95, 100, 105, 110, 105, 110, 115, 120, 125, 130, 135, 140, 145]),
  forbrenning(
      'Maks Forbrenning',
      'Litt roligere økning, for deg som vil ned i fettprosent.',
      'Kjør intervaller 3 ganger i uka, på dagene uten styrke. Avslutt med 20–30 minutter rolig.',
      _base,
      [65, 70, 75, 75, 80, 85, 90, 95, 100, 95, 100, 105, 110, 115, 120, 125, 130, 135]),
  idrett(
      'Trening for Idrett',
      'Maksstyrke uten mål om større muskler. 4 × 4 i alle øvelser.',
      'Kjør 4 × 4-intervaller 3 ganger i uka, tilpasset idretten din.',
      _sport,
      [100, 100, 100, 106, 106, 106, 112, 112, 112, 118, 118, 118, 124, 124, 124, 130, 130, 130]);

  final String label, about, cardio;
  final List<RypRow> rows;

  /// Prosent av testvekten for hver av de 18 øktene.
  final List<int> percent;
  const Ryp(this.label, this.about, this.cardio, this.rows, this.percent);

  static const weeks = 6, perWeek = 3;
  String get title => 'RYP $label';
  bool get sport => this == idrett;

  /// Reps i starttesten.
  int get testReps => sport ? 4 : 10;
  int get rest => sport ? 180 : 60;

  /// 0 er uka med 15 reps, 1 er 10 reps og 2 er 5 reps.
  int phase(int session) => switch (session ~/ perWeek) {
        0 => 0,
        1 || 2 => 1,
        _ => 2,
      };
  int reps(int session) => sport ? 4 : const [15, 10, 5][phase(session)];
  double factor(int session) =>
      percent[session.clamp(0, percent.length - 1)] / 100;

  /// Raden for øvelsen. Er den byttet ut, brukes raden til samme muskelgruppe.
  RypRow? row(String exId, String muscle) =>
      rows.where((r) => r.exId == exId).firstOrNull ??
      rows.where((r) => r.muscle == muscle).firstOrNull;

  int sets(String exId, String muscle, int session) =>
      row(exId, muscle)?.sets[phase(session)] ?? 2;

  bool drop(String exId, String muscle, int session) =>
      phase(session) == 2 && (row(exId, muscle)?.drop ?? false);

  /// Oppvarmingssett som (andel av testvekten, reps): siste vekt fra fasen med
  /// 15 reps, og fra uke 5 også tyngre vekter fra fasen med 10 reps.
  List<(double, int)> warmup(String exId, String muscle, int session) {
    final week = session ~/ perWeek + 1;
    if (week < 2 || !(row(exId, muscle)?.warm ?? false)) return const [];
    return [
      (factor(2), 5),
      if (week >= 5) (factor(5), 3),
      if (week >= 6) (factor(8), 3),
    ];
  }
}
