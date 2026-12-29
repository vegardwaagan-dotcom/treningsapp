part of 'menu.dart';

final _pools = {for (final d in DietPlan.values) d: _pool(d)};

/// Rettene som passer til dietten.
List<Dish> dishesFor(DietPlan d) => _pools[d]!;

final _meat = RegExp(
    '^(Kylling|Kalkun|Laks|Torsk|Reker|Tunfisk|Karbonadedeig|Storfe|Svin|'
    'Kokt skinke|Hyse|Sei,|Ørret|Fiske|Leverpostei|Makrell|Sild|Roastbiff|'
    'Krabbe|Fårikål|Kjøtt|Lapskaus|Høne|Steinbit|Kveite|Pizza, skinke|'
    'Lasagne, med kjøtt|Grillpølse|Karbonader|Elg|Lam|Blåskjell|Rødspette)');
bool _meatless(Dish d) => !d.parts.any((p) => _meat.hasMatch(p.food));

List<Dish> _pool(DietPlan diet) => switch (diet) {
      DietPlan.balanced => dishes,
      DietPlan.deficit => [
          for (final d in dishes)
            if (!d.parts.any(const {
              _nott, _mandler, _avokado, _smor, _peanott, _kokosLett, //
              _hummus, _leverpostei
            }.contains))
              d
        ],
      DietPlan.lowCarb => _lowCarbDishes,
      DietPlan.protein => [
          for (final d in dishes)
            if (!_meatless(d) ||
                d.slot != Slot.lunch && d.slot != Slot.dinner)
              d
        ],
      DietPlan.mediterranean => [
          for (final d in dishes)
            if (_medNames.contains((d.slot, d.name)))
              Dish(d.slot, d.name,
                  [for (final p in d.parts) p == _olje ? _oliven : p], d.how),
          ..._medDishes,
        ],
      DietPlan.vegetarian => [
          for (final d in dishes)
            if (_meatless(d)) d,
          ..._veganDishes,
        ],
      DietPlan.vegan => _veganDishes,
    };

/// En lavkarborett med en fast, liten mengde brød, poteter, ris eller frukt.
Dish _withSide(Dish d, bool even) {
  final (part, name) = switch (d.slot) {
    Slot.breakfast || Slot.lunch => d.name.startsWith('Cottage')
        ? (const Part('Havregryn', 'havregryn', 25, fixed: true), 'havregryn')
        : (_skive, 'grovt brød'),
    Slot.snack => (_epleFast, 'eple'),
    Slot.dinner => even
        ? (
            const Part('Potet, høstpotet, kokt', 'kokte poteter', 120,
                fixed: true),
            'poteter'
          )
        : (
            const Part('Ris, upolert, naturris, langkornet, kokt',
                'kokt fullkornsris', 80,
                fixed: true),
            'ris'
          ),
    Slot.evening => (
        const Part('Knekkebrød, rug, grovt', 'grovt knekkebrød', 13,
            piece: 13, fixed: true),
        'knekkebrød'
      ),
  };
  return Dish(d.slot, '${d.name} og $name', [...d.parts, part],
      '${d.how} Server med $name.');
}

// ---- Matvarer ----

const _skive = Part(
    'Brød, ekstra grovt (75-100 %), kjøpt', 'skive grovt brød', 40,
    piece: 40, many: 'skiver grovt brød', fixed: true);
const _epleFast =
    Part('Eple, uspesifisert, rå', 'eple', 150, piece: 150, fixed: true);
const _oliven = Part('Olivenolje', 'olivenolje', 5);
const _olivenMye = Part('Olivenolje', 'olivenolje', 10);
const _olivener = Part('Oliven, grønne, pickles', 'grønne oliven', 30);
const _raaEgg = Part('Egg, rå', 'egg', 112, main: true, piece: 56);
const _spinat = Part('Spinat, rå', 'spinat', 40);
const _squash = Part('Squash, zucchini, rå', 'squash', 120);
const _blomkal = Part('Blomkål, kokt', 'kokt blomkål', 130);
const _gronnPaprika = Part('Paprika, grønn, rå', 'grønn paprika', 50);
const _ost = Part('Norvegia, gulost', 'gulost', 25);
const _feta = Part('Feta, ost med geitmelk', 'fetaost', 35);
const _majones = Part('Majones, ekte', 'ekte majones', 12);
const _kremost = Part('Kremost, naturell', 'kremost', 30);
const _bacon = Part('Svin, bacon, flesk, stekt', 'stekt bacon', 15, fixed: true);
const _smorMye = Part('Smør', 'smør', 15);
const _skinke = Part('Kokt skinke', 'kokt skinke', 60, main: true);
const _tofu = Part('Tofu', 'fast tofu', 160, main: true);
const _roktTofu = Part('Tofu, røkt', 'røkt tofu', 80, main: true);
const _soyadeig = Part(
    'Plantebasert middagsdeig, soyaprotein', 'soyadeig', 140,
    main: true);
const _soyamelk = Part(
    'Soyabasert drikke, med kalsium og vitaminer (vit B2, vit B12, vit D), usøtet',
    'usøtet soyamelk',
    250);
const _soyayoghurt = Part(
    'Plantebasert produkt, med samme bruksområde som yoghurt, soyabasert, med kalsium og vitaminer (vit D, vit B12)',
    'soyayoghurt',
    200);
const _gresskar =
    Part('Gresskarkjerner', 'gresskarkjerner', 20, main: true);
const _peanottMain = Part('Peanøttsmør', 'peanøttsmør', 20, main: true);
const _hummusMain = Part('Hummus', 'hummus', 70, main: true);
const _falafel = Part('Falafel, kikertboller, hjemmelaget',
    'hjemmelaget falafel', 140,
    main: true);
const _edamame = Part('Edamamebønner, soyabønner, fryst', 'edamamebønner', 130,
    main: true);
const _nudler = Part('Nudler, fullkorn, kokt', 'kokte fullkornsnudler', 170);
const _soyasaus = Part('Soyasaus', 'soyasaus', 10);
const _quinoa = Part('Quinoa, kokt', 'kokt quinoa', 160);
const _mais = Part('Mais, hermetisk', 'mais', 50);
const _salsa = Part('Tomatsalsa', 'tomatsalsa', 60);
const _lefse = Part('Tortilla, wraps/burrito, hvetemel', 'tortillalefse', 62,
    piece: 62, many: 'tortillalefser');

// ---- Lavkarbo ----

const _lowCarbDishes = <Dish>[
  Dish(Slot.breakfast, 'Egg og bacon med avokado', [
    Part('Egg, stekt i fett', 'speilegg', 112, main: true, piece: 56),
    _bacon, _avokado
  ], 'Stek baconet sprøtt, og stek eggene i samme panne. Legg avokado ved siden av.'),
  Dish(Slot.breakfast, 'Omelett med ost', [_raaEgg, _ost, _spinat, _smor],
      'Visp eggene og stek dem i smør. Ha på ost og spinat når bunnen har satt seg.'),
  Dish(Slot.breakfast, 'Eggerøre med røkelaks', [
    Part('Eggerøre, stekt uten fett', 'eggerøre', 120, main: true),
    Part('Laks, røkt', 'røkelaks', 40, main: true),
    _avokado, _agurk
  ], 'Rør eggene på svak varme. Legg laks, avokado og agurk ved siden av.'),
  Dish(Slot.breakfast, 'Cottage cheese med valnøtter', [
    _cottage, _nott, Part('Bringebær, rå', 'bringebær', 40)
  ], 'Ha nøtter og noen få bær over.'),
  Dish(Slot.breakfast, 'Kokte egg med makrell', [
    _egg,
    Part('Makrell, varmrøkt', 'varmrøkt makrell', 40, main: true),
    Part('Seterrømme, 35 % fett', 'seterrømme', 25), _agurk
  ], 'Del eggene i to, og legg på makrell og litt rømme.'),
  Dish(Slot.breakfast, 'Omelett med skinke', [
    _raaEgg, _skinke, Part('Mozzarella, norsk', 'mozzarella', 25),
    Part('Sjampinjong, champignon, stekt', 'stekt sjampinjong', 60), _oliven
  ], 'Stek sopp og skinke i olje, hell over eggene og ha på ost.'),

  Dish(Slot.lunch, 'Laksesalat med avokado',
      [_laks, _avokado, _spinat, _agurk, _oliven],
      'Bruk gjerne kald laks. Bland alt og press over litt sitron.'),
  Dish(Slot.lunch, 'Kyllingsalat med fetaost',
      [_kylling, _feta, _olivener, _agurk, _spinat, _oliven],
      'Bland alt i en stor skål med olivenolje og litt eddik.'),
  Dish(Slot.lunch, 'Tunfisksalat med egg',
      [_tunfisk, _egg, _majones, _agurk, _spinat],
      'Mos tunfisk og egg med majones, og legg det på spinat og agurk.'),
  Dish(Slot.lunch, 'Rekesalat med egg', [_reker, _egg, _majones, _agurk],
      'Bland reker og egg i biter med majones, dill og sitron.'),
  Dish(Slot.lunch, 'Kalkunruller med ost',
      [_kalkun, _ost, _avokado, _gronnPaprika],
      'Rull ost, avokado og paprika inn i kalkunskivene.'),
  Dish(Slot.lunch, 'Omelett med fetaost', [_raaEgg, _feta, _spinat, _oliven],
      'Stek eggene i olivenolje og smuldre over fetaost.'),
  Dish(Slot.lunch, 'Blomkålsuppe med kylling', [
    _kylling, Part('Blomkål, kokt', 'kokt blomkål', 150),
    Part('Kremfløte, 37 % fett', 'kremfløte', 40), _bacon
  ], 'Kjør kokt blomkål glatt med buljong og fløte. Ha kylling og bacon på toppen.'),

  Dish(Slot.snack, 'Ost med valnøtter', [
    Part('Norvegia, gulost', 'gulost', 30, main: true), _nott
  ], 'Skjær osten i biter. Enkelt å ta med seg.'),
  Dish(Slot.snack, 'Kokte egg med majones', [_egg, _majones, _agurk],
      'Del eggene i to og ha litt majones på.'),
  Dish(Slot.snack, 'Cottage cheese med mandler', [_cottage, _mandler],
      'Strø mandlene over.'),
  Dish(Slot.snack, 'Skinkeruller med kremost', [_skinke, _kremost, _agurk],
      'Smør kremost på skinken, legg på agurk og rull sammen.'),
  Dish(Slot.snack, 'Reker med avokado', [
    Part('Reker, kokt', 'reker', 80, main: true), _avokado
  ], 'Del avokadoen i to og fyll den med reker.'),

  Dish(Slot.dinner, 'Ovnsbakt laks med brokkoli', [
    _laks, _brokkoli, Part('Sandefjordsmør', 'sandefjordsmør', 20)
  ], 'Stek laksen på 180 grader i omtrent 15 minutter. Server med smørsausen.'),
  Dish(Slot.dinner, 'Entrecôte med asparges', [
    Part('Storfe, entrecôte, stekt uten fett', 'stekt entrecôte', 150, main: true),
    Part('Asparges, hermetisk, avrent', 'asparges', 120), _smorMye
  ], 'Stek kjøttet 2–3 minutter på hver side og la det hvile. Vend aspargesen i smør.'),
  Dish(Slot.dinner, 'Kylling i fløtesaus med sopp', [
    _kylling, Part('Kremfløte, 37 % fett', 'kremfløte', 50),
    Part('Sjampinjong, champignon, stekt', 'stekt sjampinjong', 80), _brokkoli
  ], 'Stek kylling og sopp, hell på fløte og la det småkoke til kyllingen er gjennomstekt.'),
  Dish(Slot.dinner, 'Torsk og bacon med blomkål',
      [_torsk, _bacon, _blomkal, _smorMye],
      'Bak torsken på 180 grader i 12–15 minutter. Ha sprøtt bacon og smeltet smør over.'),
  Dish(Slot.dinner, 'Kjøttdeig med squash', [
    Part('Kjøttdeig, storfe, stekt uten fett', 'stekt kjøttdeig', 130, main: true),
    _squash, Part('Tomat, hakket, tetrapak', 'hakkede tomater', 80),
    Part('Parmesan, Parmigiano Reggiano, ost', 'parmesan', 15), _oliven
  ], 'Skjær squashen i tynne strimler og stek dem raskt. Ha over kjøttsaus og parmesan.'),
  Dish(Slot.dinner, 'Nakkekoteletter med rosenkål', [
    Part('Svin, nakkekoteletter, stekt uten fett', 'stekt nakkekotelett', 140, main: true),
    Part('Rosenkål, kokt', 'kokt rosenkål', 100), _smorMye
  ], 'Stek kotelettene til de er gjennomstekt. Vend rosenkålen i smør.'),
  Dish(Slot.dinner, 'Reker i kokosmelk med spinat', [
    Part('Reker, kokt', 'reker', 170, main: true),
    Part('Kokosmelk, hermetisk', 'kokosmelk', 100),
    Part('Spinat, rå', 'spinat', 80), _squash
  ], 'Kok kokosmelk med karri og squash i 5 minutter. Ha i spinat og reker til slutt.'),
  Dish(Slot.dinner, 'Burger uten brød med ost',
      [_deig, _ost, _avokado, _majones, _agurk, _spinat],
      'Form deigen til burgere, stek dem godt og legg dem på spinat med ost og avokado.'),
  Dish(Slot.dinner, 'Ørret med rømme', [
    Part('Ørret, oppdrett, kokt', 'kokt ørret', 150, main: true),
    Part('Seterrømme, 35 % fett', 'seterrømme', 35),
    Part('Agurk, norsk, rå', 'agurk', 100), _brokkoli
  ], 'La ørreten trekke i lettsaltet vann i 8–10 minutter. Server med rømme og agurk.'),
  Dish(Slot.dinner, 'Pestokylling med squash', [
    _kylling, Part('Pesto, grønn, kjøpt', 'grønn pesto', 15, fixed: true),
    Part('Mozzarella, norsk', 'mozzarella', 25), _squash, _oliven
  ], 'Legg pesto og ost på kyllingen og stek på 200 grader i 25 minutter, til den er gjennomstekt.'),
  Dish(Slot.dinner, 'Sei med blomkål og smør', [
    Part('Sei, kokt', 'kokt sei', 180, main: true), _blomkal, _smorMye, _majones
  ], 'La seien trekke i lettsaltet vann i 6–8 minutter. Ha smeltet smør over.'),
  Dish(Slot.dinner, 'Kalkun med fetaost', [
    Part('Kalkun, brystfilet, uten skinn, ovnsstekt', 'stekt kalkunfilet', 130, main: true),
    _feta, _gronnPaprika, _olivener, _olivenMye
  ], 'Stek kalkunen til den er gjennomstekt. Server med paprika, oliven og fetaost.'),

  Dish(Slot.evening, 'Omelett med spinat', [_raaEgg, _spinat, _smor],
      'Stek eggene i smør og vend inn spinaten.'),
  Dish(Slot.evening, 'Cottage cheese med valnøtter', [_cottage, _nott],
      'Strø nøttene over.'),
  Dish(Slot.evening, 'Røkelaks med kremost', [
    Part('Laks, røkt', 'røkelaks', 50, main: true), _kremost, _agurk
  ], 'Smør kremost på laksen, legg på agurk og rull sammen.'),
  Dish(Slot.evening, 'Ost med oliven', [
    Part('Norvegia, gulost', 'gulost', 30, main: true), _olivener
  ], 'Skjær osten i terninger og spis med oliven.'),
  Dish(Slot.evening, 'Kalkun med avokado', [_kalkun, _avokado],
      'Legg avokado i skiver på kalkunen.'),
  ..._moreLowCarb,
];

// ---- Middelhavsmat ----

const _medNames = {
  (Slot.breakfast, 'Yoghurt med havregryn og bringebær'),
  (Slot.breakfast, 'Grovt brød med egg og avokado'),
  (Slot.breakfast, 'Omelett med spinat og ost'),
  (Slot.lunch, 'Linsesuppe med grovt brød'),
  (Slot.lunch, 'Kikertsalat med fetaost og kylling'),
  (Slot.lunch, 'Quinoasalat med laks'),
  (Slot.lunch, 'Kyllingsalat med fullkornspasta'),
  (Slot.lunch, 'Brødskiver med tunfisk og egg'),
  (Slot.snack, 'Eple med cottage cheese og nøtter'),
  (Slot.snack, 'Yoghurt med bringebær'),
  (Slot.snack, 'Gulrot med hummus og kalkun'),
  (Slot.snack, 'Appelsin, mandler og skyr'),
  (Slot.dinner, 'Ovnsbakt laks med poteter og brokkoli'),
  (Slot.dinner, 'Reker med fullkornspasta og tomat'),
  (Slot.dinner, 'Kyllinggryte med kikerter'),
  (Slot.dinner, 'Tunfiskpasta'),
  (Slot.dinner, 'Kylling med quinoa og ovnsbakt paprika'),
  (Slot.dinner, 'Linsegryte med ris'),
  (Slot.evening, 'Cottage cheese med bær'),
  (Slot.evening, 'Yoghurt med havregryn og eple'),
  (Slot.evening, 'Knekkebrød med makrell i tomat'),
  (Slot.evening, 'Skive med egg og tomat'),
  (Slot.breakfast, 'Yoghurt med pære og valnøtter'),
  (Slot.breakfast, 'Kvarg med kiwi og havregryn'),
  (Slot.lunch, 'Bulgursalat med kylling'),
  (Slot.lunch, 'Couscoussalat med kikerter og fetaost'),
  (Slot.lunch, 'Tunfisksalat med poteter og egg'),
  (Slot.snack, 'Pære med cottage cheese'),
  (Slot.snack, 'Yoghurt med pistasjnøtter'),
  (Slot.dinner, 'Blåskjell i tomat med spagetti'),
  (Slot.dinner, 'Laks med couscous og squash'),
  (Slot.dinner, 'Egg i tomatsaus med brød'),
  (Slot.dinner, 'Halloumi med bulgur og paprika'),
  (Slot.evening, 'Kvarg med bringebær'),
  (Slot.evening, 'Yoghurt med pære'),
};

const _medDishes = <Dish>[
  Dish(Slot.breakfast, 'Grovt brød med fetaost og tomat', [
    _brod, Part('Feta, ost med geitmelk', 'fetaost', 30, main: true), _egg,
    _tomat, _oliven
  ], 'Legg tomat, egg og fetaost på brødet og drypp over olivenolje.'),
  Dish(Slot.breakfast, 'Gresk yoghurt med valnøtter og honning',
      [_yoghurt, _nott, Part('Honning', 'honning', 10), _eple],
      'Skjær eplet i biter og ha nøtter og honning over.'),
  Dish(Slot.lunch, 'Bønnesalat med tunfisk', [
    Part('Hvite bønner, store, hermetisk', 'hvite bønner', 150), _tunfisk,
    _tomat, _paprika, _olivener, _oliven
  ], 'Skyll bønnene og bland alt med olivenolje og sitron.'),
  Dish(Slot.dinner, 'Torsk med hvite bønner og oliven', [
    _torsk, Part('Hvite bønner, store, hermetisk', 'hvite bønner', 170),
    _hakket, _olivener, _olivenMye
  ], 'Kok tomat, bønner og oliven i 10 minutter. Legg i torsken og la den trekke i 8 minutter.'),
  Dish(Slot.dinner, 'Makrell med bulgur og tomat', [
    Part('Makrell, varmrøkt', 'varmrøkt makrell', 100, main: true),
    Part('Bulgurgryn, kokt', 'kokt bulgur', 180), _tomat, _agurk, _oliven
  ], 'Bland bulgur, tomat og agurk med sitron og persille. Legg makrellen på toppen.'),
  Dish(Slot.dinner, 'Kylling med couscous og squash', [
    _kylling, Part('Couscous, kokt', 'kokt couscous', 140), _squash, _paprika,
    _olivenMye
  ], 'Stek kyllingen til den er gjennomstekt, og stek grønnsakene i olivenolje.'),
  ..._moreMed,
];

// ---- Vegan. Brukes også i vegetarmenyen. ----

const _veganDishes = <Dish>[
  Dish(Slot.breakfast, 'Havregrøt med soyamelk og blåbær',
      [_havre, _soyamelk, _gresskar, _blabar],
      'Kok havregryn i soyamelk. Ha bær og gresskarkjerner på toppen.'),
  Dish(Slot.breakfast, 'Grovt brød med røkt tofu og hummus',
      [_brod, _roktTofu, _hummus, _paprika],
      'Smør hummus på brødet og legg på tofu i skiver og paprika.'),
  Dish(Slot.breakfast, 'Tofurøre med grovt brød',
      [_tofu, _brod, _spinat, _tomat, _olje],
      'Smuldre tofuen og stek den i olje med gurkemeie, salt og pepper. Ha i spinat til slutt.'),
  Dish(Slot.breakfast, 'Soyayoghurt med havregryn og bringebær',
      [_soyayoghurt, _havre, _gresskar, _bringebar],
      'Bland alt i en skål.'),
  Dish(Slot.breakfast, 'Grovt brød med peanøttsmør og banan',
      [_brod, _peanottMain, _banan, _soyamelk],
      'Smør peanøttsmør på brødet, legg på banan og drikk soyamelk til.'),

  Dish(Slot.lunch, 'Linsesuppe med gulrot', [
    Part('Linser, røde, hermetisk', 'røde linser', 250, main: true),
    _hakket, _lok, _gulrot, _brod, _olje
  ], 'Fres løk og gulrot, ha i tomater og linser og kok i 15 minutter. Spis med brød.'),
  Dish(Slot.lunch, 'Quinoasalat med edamame',
      [_edamame, _quinoa, _paprika, _agurk, _olje],
      'Kok bønnene i 4 minutter og bland alt med lime og litt soyasaus.'),
  Dish(Slot.lunch, 'Wrap med falafel', [_falafel, _lefse, _hummus, _tomat, _agurk],
      'Varm falafelen og rull den inn i lefsen med hummus og grønnsaker.'),
  Dish(Slot.lunch, 'Kikertsalat med avokado', [
    Part('Kikerter, kokt', 'kokte kikerter', 180, main: true),
    _avokado, _tomat, _paprika, _brod
  ], 'Bland kikerter, avokado og grønnsaker med sitron. Spis med brød.'),
  Dish(Slot.lunch, 'Nudler med tofu', [_tofu, _nudler, _wok, _soyasaus],
      'Stek tofuen sprø, ha i grønnsakene og vend inn nudlene.'),
  Dish(Slot.lunch, 'Bønnesalat med ris og mais', [
    Part('Svarte bønner, hermetisk', 'svarte bønner', 220, main: true),
    _ris, _mais, _salsa, _avokado
  ], 'Skyll bønnene og bland alt med lime og koriander.'),

  Dish(Slot.snack, 'Gulrot med hummus',
      [_hummusMain, Part('Gulrot, norsk, rå', 'gulrot', 100), _knekke],
      'Skjær gulroten i staver og dypp dem i hummus.'),
  Dish(Slot.snack, 'Eple med peanøttsmør', [_peanottMain, _eple],
      'Del eplet i båter og ha på peanøttsmør.'),
  Dish(Slot.snack, 'Soyayoghurt med valnøtter',
      [_soyayoghurt, _gresskar, _nott], 'Ha nøtter og kjerner over.'),
  Dish(Slot.snack, 'Edamame og appelsin', [
    _edamame, Part('Appelsin, rå', 'appelsin', 150, piece: 150, many: 'appelsiner')
  ], 'Kok bønnene i 4 minutter og ha på litt salt.'),
  Dish(Slot.snack, 'Riskaker med peanøttsmør', [
    Part('Riskaker, usaltet', 'riskake', 16, piece: 8, many: 'riskaker'),
    _peanottMain
  ], 'Smør peanøttsmør på riskakene.'),

  Dish(Slot.dinner, 'Tofuwok med ris', [_tofu, _wok, _ris, _olje, _soyasaus],
      'Stek tofuen sprø i olje. Ha i grønnsakene de siste minuttene.'),
  Dish(Slot.dinner, 'Bønnechili med ris', [
    Part('Kidneybønner, røde, hermetisk', 'kidneybønner', 250, main: true),
    _hakket, _paprika, _lok, _ris, _avokado
  ], 'Kok alt unntatt ris og avokado med chili og spisskummen i 20 minutter.'),
  Dish(Slot.dinner, 'Linsegryte med kokosmelk', [
    Part('Linser, grønne, kokt', 'kokte linser', 220, main: true),
    _kokosLett, _gulrot, _spinat, _ris
  ], 'Kok linser, gulrot og kokosmelk med karri i 15 minutter. Ha i spinat til slutt.'),
  Dish(Slot.dinner, 'Spagetti med soyadeig',
      [_soyadeig, _pasta, _hakket, _lok, _gulrot],
      'Stek deigen med løk og gulrot. Ha i tomat og la sausen koke i 15 minutter.'),
  Dish(Slot.dinner, 'Kikertcurry med spinat', [
    Part('Kikerter, kokt', 'kokte kikerter', 200, main: true),
    _kokosLett, Part('Spinat, rå', 'spinat', 60), _hakket, _ris
  ], 'Kok kikerter, tomat og kokosmelk med karri i 15 minutter. Ha i spinat til slutt.'),
  Dish(Slot.dinner, 'Taco med soyadeig',
      [_soyadeig, _lefse, _salsa, _mais, _agurk, _avokado],
      'Stek deigen med tacokrydder og fyll lefsene med mye grønt.'),
  Dish(Slot.dinner, 'Falafel med couscous og tahini', [
    _falafel, Part('Couscous, kokt', 'kokt couscous', 120),
    Part('Sesampostei/-pasta, tahini', 'tahini', 10), _tomat, _agurk
  ], 'Rør tahini med sitron og litt vann til en saus. Server med salat.'),
  Dish(Slot.dinner, 'Tempeh med nudler', [
    Part('Tempeh, soyabønneprodukt', 'tempeh', 140, main: true),
    _nudler, _wok, _soyasaus
  ], 'Stek tempeh i skiver til den er gyllen. Vend inn grønnsaker og nudler.'),
  Dish(Slot.dinner, 'Seitan med poteter og brokkoli', [
    Part('Seitan, av hvetegluten', 'seitan', 120, main: true),
    _potet, _brokkoli, _olje
  ], 'Stek seitan i skiver i olje. Server med poteter og brokkoli.'),
  Dish(Slot.dinner, 'Soyaburger med søtpotet', [
    Part('Plantebasert burger, soyaprotein', 'soyaburger', 150, main: true),
    Part('Søtpotet, ovnsstekt', 'ovnsbakt søtpotet', 200), _tomat, _spinat, _olje
  ], 'Bak søtpotet i båter på 200 grader i 30 minutter. Stek burgeren i olje.'),

  Dish(Slot.evening, 'Skive med røkt tofu',
      [_brodEn, _roktTofu, _paprika], 'Legg tofu og paprika på brødet.'),
  Dish(Slot.evening, 'Knekkebrød med hummus', [_knekke, _hummusMain, _tomat],
      'Smør hummus på knekkebrødene og legg på tomat.'),
  Dish(Slot.evening, 'Soyayoghurt med bringebær',
      [_soyayoghurt, _gresskar, _bringebar, _havre],
      'Ha bær, kjerner og havregryn over.'),
  Dish(Slot.evening, 'Skive med peanøttsmør og soyamelk',
      [_brodEn, _peanottMain, _soyamelk],
      'Smør peanøttsmør på brødet og drikk soyamelk til.'),
  Dish(Slot.evening, 'Liten havregrøt med soyamelk',
      [Part('Havregryn', 'havregryn', 30), _soyamelk, _gresskar, _blabar],
      'Kok havregryn i soyamelk og ha bær på toppen.'),
  ..._moreVegan,
];

const _brodEn = Part(
    'Brød, ekstra grovt (75-100 %), kjøpt', 'skive grovt brød', 40,
    piece: 40, many: 'skiver grovt brød');
