import 'package:material_ui/material_ui.dart';

import 'food.dart';
import 'food_pics.dart';
import 'menu.dart';
import 'ui.dart';

final _byName = {
  for (final e in foodPics.entries)
    for (final name in e.value.split('|')) name: e.key,
};

/// Bildet av matvaren. Null når appen ikke har noe som passer.
String? picOf(String food) => _byName[food];

/// Bildet av matvaren, retten eller varetypen.
String? picFor(Food f) => picOf(f.name) ?? f.pic;

/// Et eget bilde av retten når det finnes.
String? dishPicOf(Dish d) {
  if (dishPics[d.name] case final own?) return own;
  // Lavkarboretter med tilbehør heter det samme med «og …» til slutt.
  final i = d.name.lastIndexOf(' og ');
  return i < 0 ? null : dishPics[d.name.substring(0, i)];
}

Widget _asset(String key, double px, BuildContext context) => Image.asset(
  'assets/food/$key.webp',
  fit: BoxFit.cover,
  cacheWidth: (px * MediaQuery.devicePixelRatioOf(context)).round(),
  excludeFromSemantics: true,
  errorBuilder: (_, _, _) => const _NoPic(),
);

class _NoPic extends StatelessWidget {
  const _NoPic();
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: surface2,
    child: Center(child: Icon(Icons.restaurant, size: 24, color: muted)),
  );
}

/// Kvadratisk bilde av en matvare. Varer uten bilde får et nøytralt ikon.
class FoodPic extends StatelessWidget {
  final Food food;
  final double size;
  const FoodPic(this.food, {super.key, this.size = 60});

  @override
  Widget build(BuildContext context) {
    final key = picFor(food), url = food.image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size > 100 ? 18 : 12),
      child: SizedBox.square(
        dimension: size,
        child: key != null
            ? _asset(key, size, context)
            : url != null
            ? Image.network(
                url,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const _NoPic(),
              )
            : const _NoPic(),
      ),
    );
  }
}

/// En matvare i en liste: bilde, og så navn, kalorier og [detail] under
/// hverandre, så lange navn får hele bredden.
class FoodRow extends StatelessWidget {
  final Food food;
  final num? kcal;
  final String detail;
  final VoidCallback onTap;
  const FoodRow(this.food,
      {super.key,
      required this.kcal,
      required this.detail,
      required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            FoodPic(food, size: 76),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(food.name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(formatKcal(kcal),
                        style: const TextStyle(
                            fontSize: 17, fontFeatures: tabular)),
                    const SizedBox(height: 2),
                    Text(detail, style: mutedText),
                  ]),
            ),
          ]),
        ),
      );
}

/// Bilde av retten. Har appen ikke noe eget, vises det den er laget av.
class DishPic extends StatelessWidget {
  final Dish dish;
  final double height;
  const DishPic(this.dish, {super.key, this.height = 170});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: LayoutBuilder(
      builder: (context, box) {
        final own = dishPicOf(dish);
        if (own != null) return _asset(own, box.maxWidth, context);
        final keys = dishParts(dish);
        if (keys.isEmpty) return const _NoPic();
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, k) in keys.indexed) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(child: _asset(k, height, context)),
            ],
          ],
        );
      },
    ),
  );
}

/// Opptil tre bilder av det viktigste i retten. Hovedsaken kommer først, og
/// olje, smør og krydder er ikke med.
List<String> dishParts(Dish d) => {
  for (final main in [true, false])
    for (final p in d.parts)
      if (p.main == main && (main || p.grams >= 20)) ?picOf(p.food),
}.take(3).toList();

/// Fotograf og lisens for bildene med disse navnene.
class PicCredit extends StatelessWidget {
  final List<String> keys;

  /// Bildet viser en lignende rett, ikke akkurat denne oppskriften.
  final bool similar;
  const PicCredit(this.keys, {super.key, this.similar = false});

  @override
  Widget build(BuildContext context) => keys.isEmpty
      ? const SizedBox.shrink()
      : Text(
          '${similar ? 'Bildet viser noe som ligner. ' : ''}'
          'Foto: ${[for (final k in keys) picCredits[k]].join('; ')}. Wikimedia Commons, beskåret.',
          style: mutedText.copyWith(fontSize: 14),
        );
}
