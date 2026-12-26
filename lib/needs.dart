import 'dart:math';

import 'diary.dart';
import 'diet.dart';
import 'garmin.dart';
import 'health.dart';

/// Hva man vil oppnå med maten.
enum Aim {
  down('Ned i vekt'),
  muscle('Bygge muskler'),
  up('Opp i vekt');

  final String label;
  const Aim(this.label);

  /// Mulig tempo i gram per uke. Muskler bygges med et lite, fast overskudd.
  List<int> get paces => switch (this) {
        down || up => const [250, 500, 750, 1000, 1500, 2000],
        muscle => const [],
      };

  /// Protein i gram per kilo. Over 1,8 gir ingen kjent ekstra effekt.
  double get protein => this == up ? 1.6 : 1.8;
}

/// Hvor aktiv man er, og hva hvileforbrenningen ganges med.
enum Active {
  low('Lite', 'Sitter mest og trener sjelden', 1.2),
  some('Litt', 'Trener 1–3 ganger i uka', 1.375),
  much('Mye', 'Trener 3–5 ganger i uka', 1.55),
  very('Svært mye', 'Trener nesten hver dag eller har tungt arbeid', 1.725);

  final String label, about;
  final double factor;
  const Active(this.label, this.about, this.factor);
}

/// Kilokalorier i en kilo kroppsvekt.
const _perKilo = 7700;

/// Tempoet i gram per uke som et underskudd eller overskudd per dag gir.
int paceOf(int kcal) => (kcal * 7000 / _perKilo).round();
int kcalOf(int pace) => (pace * _perKilo / 7000 / 5).round() * 5;

/// Siste vekt fra Garmin-vekten, ellers fra Health.
double? scaleWeight() =>
    garmin.list.lastOrNull?.weight ??
    health.data[HealthKind.weight]?.lastOrNull?.value;

/// Det brukeren har fylt inn.
class Needs {
  final bool male;
  final int born, height;

  /// Tempo i gram per uke. Underskuddet i kalorier følger av det.
  final int pace;

  /// Null når vekten hentes fra [scaleWeight].
  final double? ownWeight;
  final Active active;
  final Aim aim;

  /// Lagres for seg, for dietten gjelder også uten et mål.
  final DietPlan diet;
  final int carbLimit;
  const Needs(
      {this.male = true,
      this.born = 1985,
      this.height = 175,
      this.ownWeight,
      this.active = Active.some,
      this.aim = Aim.down,
      this.pace = 500,
      this.diet = DietPlan.balanced,
      this.carbLimit = 20});

  Needs copy(
          {bool? male,
          int? born,
          int? height,
          double? Function()? ownWeight,
          Active? active,
          Aim? aim,
          int? pace,
          DietPlan? diet,
          int? carbLimit}) =>
      Needs(
          male: male ?? this.male,
          born: born ?? this.born,
          height: height ?? this.height,
          ownWeight: ownWeight == null ? this.ownWeight : ownWeight(),
          active: active ?? this.active,
          aim: aim ?? this.aim,
          pace: pace ?? this.pace,
          diet: diet ?? this.diet,
          carbLimit: carbLimit ?? this.carbLimit);

  /// Kaloriunderskudd går bare sammen med å gå ned i vekt.
  Needs withDiet(DietPlan d) => d == DietPlan.deficit && aim != Aim.down
      ? copy(diet: d, aim: Aim.down, pace: 500)
      : copy(diet: d);
  Needs withAim(Aim a) => copy(
      aim: a,
      diet: diet == DietPlan.deficit && a != Aim.down ? DietPlan.balanced : null);

  Map<String, dynamic> toJson() => {
        'male': male,
        'born': born,
        'height': height,
        'weight': ?ownWeight,
        'active': active.name,
        'aim': aim.name,
        'pace': pace,
      };
  factory Needs.fromJson(Map<String, dynamic> j) => Needs(
      male: j['male'],
      born: j['born'],
      height: j['height'],
      ownWeight: (j['weight'] as num?)?.toDouble(),
      active: Active.values.byName(j['active']),
      aim: Aim.values.byName(j['aim']),
      pace: j['pace']);

  double get weight => ownWeight ?? scaleWeight() ?? 80;
  int get age => DateTime.now().year - born;
  double get _m2 => height * height / 10000;
  double get bmi => weight / _m2;

  /// Hvileforbrenning etter Mifflin-St Jeor.
  double get resting =>
      10 * weight + 6.25 * height - 5 * age + (male ? 5 : -161);

  /// Det man forbruker på en dag, og holder vekten på.
  double get burned => resting * active.factor;

  /// Undervektige skal ikke ned i vekt.
  bool get tooLight => aim == Aim.down && bmi < 18.5;

  double get _wanted => switch (aim) {
        Aim.down => tooLight ? 0 : -pace * _perKilo / 7000,
        Aim.up => pace * _perKilo / 7000,
        Aim.muscle => burned * .1,
      };

  /// Aldri under 1200 kcal for kvinner og 1500 for menn. Den som forbruker
  /// mindre enn det, holder vekten.
  double get _least => min(burned, male ? 1500.0 : 1200.0);
  /// Raskere enn det som vanligvis anbefales.
  bool get fast => aim.paces.isNotEmpty && pace > 1000 && !tooLight;
  bool get limited => burned + _wanted < _least - 1;

  /// Mål per dag, rundet til nærmeste ti.
  int get kcal => (max(burned + _wanted, _least) / 10).round() * 10;

  /// Kilo per uke målet tilsvarer. Minus er ned.
  double get weekly => (kcal - burned) * 7 / _perKilo;

  /// Protein regnes av høyst vekten ved en BMI på 30, for fettvev trenger lite.
  /// Proteinet i plantekost er vanskeligere å få nok av uten pulver.
  int get protein {
    final (perKilo, most) = switch (diet) {
      DietPlan.protein => (2.2, .4),
      DietPlan.vegetarian || DietPlan.vegan => (1.5, .3),
      _ => (aim.protein, .35),
    };
    return min(min(weight, 30 * _m2) * perKilo, kcal * most / 4).round();
  }

  /// Mest karbohydrat på en dag. Resten av energien er da fett.
  int? get maxCarbs => diet == DietPlan.lowCarb ? carbLimit : null;

  int get carbs {
    final rest = ((kcal * (1 - diet.fat) - protein * 4) / 4).round();
    return min(rest, maxCarbs ?? rest);
  }

  int get fat => ((kcal - protein * 4 - carbs * 4) / 9).round();

  // Helsedirektoratets råd for voksne.
  int get fiber => male ? 35 : 25;
  double get water => male ? 2.5 : 2;

  int of(Nutrient n) => switch (n) {
        Nutrient.protein => protein,
        Nutrient.carbs => carbs,
        Nutrient.fat => fat,
        Nutrient.fiber => fiber,
        Nutrient.salt => maxSalt,
      };

  /// Anbefalt inntak per dag av (navn, mengde, gode kilder):
  /// https://www.helsedirektoratet.no/rapporter/referanseverdier-for-energi-og-naeringsstoffer
  List<(String, String, String)> get vitamins {
    final a = age;
    String zinc() => male
        ? a <= 50 ? '12,7' : a <= 70 ? '12,4' : '12,1'
        : a <= 50 ? '9,7' : a <= 70 ? '9,5' : '9,3';
    return [
      ('Vitamin A', '${(male ? 800 : 700) - (a > 70 ? 50 : 0)} µg',
          'Gulrot, egg, lever'),
      ('Vitamin C', '${male ? 110 : 95} mg', 'Frukt, bær, paprika'),
      ('Vitamin D', '${a >= 75 ? 20 : 10} µg', 'Fet fisk, tran, beriket melk'),
      ('Vitamin E', '${male ? 11 : a > 50 ? 9 : 10} mg',
          'Planteoljer, nøtter'),
      ('Folat', '330 µg', 'Grønne grønnsaker, bønner'),
      ('Vitamin B12', '4 µg', 'Fisk, kjøtt, melk, egg'),
      ('Kalsium', '${a <= 24 ? 1000 : 950} mg', 'Melk, yoghurt, ost'),
      ('Jern', '${male ? 9 : a <= 50 ? 15 : a <= 70 ? 8 : 7} mg',
          'Kjøtt, grovt brød, linser'),
      ('Magnesium', '${male ? 350 : 300} mg', 'Grovt korn, nøtter'),
      ('Sink', '${zinc()} mg', 'Kjøtt, ost, grovt korn'),
      ('Jod', '150 µg', 'Hvit fisk, melk'),
      ('Kalium', '3500 mg', 'Potet, banan, grønnsaker'),
      ('Selen', '${male ? a > 70 ? 85 : 90 : 75} µg', 'Fisk, egg, kjøtt'),
    ];
  }
}
