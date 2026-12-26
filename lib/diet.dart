/// Diettene man kan velge. De styrer tallene i kalkulatoren og rettene på
/// ukemenyen.
enum DietPlan {
  balanced('Vanlig',
      'Variert mat med grovt korn, grønnsaker, fisk og magert kjøtt.'),
  deficit('Kaloriunderskudd',
      'Mettende mat uten de feteste rettene. For deg som vil ned i vekt.'),
  lowCarb('Lavkarbo',
      'Egg, fisk, kjøtt, ost og grønnsaker. Du velger selv hvor lite karbohydrat du vil ha.',
      note:
          'Snakk med legen først hvis du bruker medisin for diabetes eller blodtrykk, er gravid eller har en nyresykdom. '
          'Helsedirektoratet anbefaler mer karbohydrat og fiber enn dette.'),
  protein('Proteinrik',
      'Ekstra mye protein fra kylling, fisk, egg og skyr. Det metter godt.',
      note: 'Har du en nyresykdom, må du snakke med legen først.'),
  mediterranean('Middelhavsmat',
      'Fisk, olivenolje, bønner, nøtter og mange grønnsaker.',
      fat: .35),
  vegetarian('Vegetar', 'Uten kjøtt og fisk, men med egg og melk.'),
  vegan('Vegan', 'Bare mat fra planter.',
      note:
          'Du må ta tilskudd av vitamin B12. Pass også på jod og vitamin D.');

  final String label, about;

  /// Andel av energien fra fett når karbohydratene ikke er begrenset, som
  /// ved [lowCarb].
  final double fat;
  final String? note;
  const DietPlan(this.label, this.about,
      {this.fat = .3, this.note});
}

/// Grensene man kan velge for lavkarbo, i gram om dagen.
const carbLimits = [20, 25, 30, 40, 50, 60, 75, 100];
