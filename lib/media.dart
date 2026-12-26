// Oversikt over bildene i assets/. Kilder og lisenser: assets/KILDER.md

class Media {
  /// Antall tegninger: `assets/ex/ID_1.webp` og oppover.
  final int frames;

  /// Øvelsens nummer på wger.de når det finnes et videoklipp.
  final int? wger;

  /// Tegningene er fra Everkinetic. Ellers er de laget til appen.
  final bool everkinetic;
  const Media(this.frames, {this.wger, this.everkinetic = false});
}

const media = <String, Media>{
  'beinhev': Media(2),
  'beinpress': Media(2, wger: 371, everkinetic: true),
  'benk': Media(2, wger: 73, everkinetic: true),
  'bicepscurl': Media(2, wger: 92, everkinetic: true),
  'burpees': Media(4),
  'dips': Media(2, wger: 194, everkinetic: true),
  'facepull': Media(1, wger: 222),
  'flies': Media(2, wger: 238, everkinetic: true),
  'fransk': Media(2, wger: 246, everkinetic: true),
  'frontboy': Media(2, wger: 257, everkinetic: true),
  'hammercurl': Media(2, wger: 272, everkinetic: true),
  'hipthrust': Media(1, wger: 294),
  'kabelroing': Media(2, wger: 1117, everkinetic: true),
  'kneboy': Media(2, wger: 615, everkinetic: true),
  'kneboy_kropp': Media(2),
  'legcurl': Media(2, wger: 366, everkinetic: true),
  'legext': Media(2, everkinetic: true),
  'manualroing': Media(2, wger: 81, everkinetic: true),
  'markloft': Media(2, wger: 184, everkinetic: true),
  'mountain': Media(2),
  'nedtrekk': Media(2, wger: 355, everkinetic: true),
  'planke': Media(1),
  'pullups': Media(2, wger: 475, everkinetic: true),
  'pushups': Media(2, everkinetic: true),
  'rdl': Media(2, wger: 507, everkinetic: true),
  'roing': Media(2, wger: 83, everkinetic: true),
  'rygghev': Media(2, everkinetic: true),
  'seteloft': Media(2, everkinetic: true),
  'sidehev': Media(2, wger: 348, everkinetic: true),
  'sideplanke': Media(2, everkinetic: true),
  'situps': Media(2),
  'skrabenk': Media(2, wger: 537, everkinetic: true),
  'skulderpress': Media(2, wger: 566, everkinetic: true),
  'tahev': Media(2, wger: 622, everkinetic: true),
  'triceps': Media(2, wger: 660, everkinetic: true),
  'utfall': Media(2, wger: 205, everkinetic: true),
  'utfall_kropp': Media(2),
};
