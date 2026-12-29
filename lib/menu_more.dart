part of 'menu.dart';

// ---- Matvarer ----

const _kvarg = Part('Kvarg, 1 % fett, Kesam', 'mager kvarg', 180, main: true);
const _kiwi = Part('Kiwi, rå', 'kiwi', 75, piece: 75);
const _mango = Part('Mango, rå', 'mango', 100);
const _paere = Part('Pære, uspesifisert, rå', 'pære', 140, piece: 140, many: 'pærer');
const _jordbar = Part('Jordbær, rå', 'jordbær', 100);
const _solsikke = Part('Solsikkefrø', 'solsikkefrø', 10);
const _rugbrod = Part('Rugbrød, grovt (50-75 %), kjøpt', 'skive rugbrød', 80,
    piece: 40, many: 'skiver rugbrød');
const _rugbrodEn = Part(
    'Rugbrød, grovt (50-75 %), kjøpt', 'skive rugbrød', 40,
    piece: 40, many: 'skiver rugbrød');
const _pita = Part('Pitabrød, fint, kjøpt', 'pitabrød', 80, piece: 80);
const _rundstykke = Part('Rundstykke, grovt, kjøpt', 'grovt rundstykke', 70,
    piece: 70, many: 'grove rundstykker');
const _roastbiff = Part('Roastbiff, skiver', 'roastbiff', 70, main: true);
const _lettost = Part('Norvegia, gulost, lett', 'lett gulost', 25, main: true);
const _speilegg = Part('Egg, stekt i fett', 'speilegg', 112,
    main: true, piece: 56);
const _bulgur = Part('Bulgurgryn, kokt', 'kokt bulgur', 180);
const _couscous = Part('Couscous, kokt', 'kokt couscous', 140);
const _risnudler = Part('Risnudler, kokt', 'kokte risnudler', 140);
const _sotpotet = Part('Søtpotet, ovnsstekt', 'ovnsbakt søtpotet', 200);
const _erter = Part('Erter, grønne, hermetisk, avrent', 'grønne erter', 80);
const _sopp =
    Part('Sjampinjong, champignon, stekt', 'stekt sjampinjong', 80);
const _purre = Part('Purre, kokt', 'kokt purre', 100);
const _rosenkal = Part('Rosenkål, kokt', 'kokt rosenkål', 100);
const _biff = Part('Storfe, ytrefilet, stekt uten fett', 'stekt biff', 130,
    main: true);
const _kyllingdeig = Part('Kjøttdeig, kylling, stekt uten fett',
    'stekt kyllingkjøttdeig', 140,
    main: true);
const _elg =
    Part('Elg, lårstek, ovnsstekt', 'stekt elgstek', 140, main: true);
const _kikerter = Part('Kikerter, kokt', 'kokte kikerter', 180, main: true);
const _linser = Part('Linser, grønne, kokt', 'kokte linser', 200, main: true);
const _knekkeTre = Part('Knekkebrød, rug, grovt', 'grovt knekkebrød', 39,
    piece: 13, many: 'grove knekkebrød');

// ---- Vanlig meny ----

const _moreDishes = <Dish>[
  Dish(Slot.breakfast, 'Kvarg med kiwi og havregryn',
      [_kvarg, _kiwi, _havre, _mandler],
      'Rør kvargen myk med litt vann eller melk. Ha kiwi, havregryn og mandler over.'),
  Dish(Slot.breakfast, 'Havregrøt med eple og kanel',
      [_havre, _melk, _kvarg, _eple],
      'Kok havregryn og eplebiter i melk og litt vann. Ha kvarg og kanel på toppen.'),
  Dish(Slot.breakfast, 'Grove pannekaker med blåbær', [
    Part('Pannekaker, grove', 'grove pannekaker', 180), _cottage, _blabar
  ], 'Lag røre av grovt mel, egg og melk. Stek tynne pannekaker og fyll dem med cottage cheese og bær.'),
  Dish(Slot.breakfast, 'Rugbrød med sild og egg', [
    _rugbrod,
    Part('Sild, sursild, innlagt, avrent', 'sursild', 60, main: true),
    _egg, _agurk
  ], 'Legg egg i skiver, sild og agurk på rugbrødet.'),
  Dish(Slot.breakfast, 'Grovt brød med speilegg og tomat',
      [_brod, _speilegg, _tomat, _melk],
      'Stek eggene på middels varme. Legg dem på brødet med tomat ved siden av.'),
  Dish(Slot.breakfast, 'Knekkebrød med brunost og egg', [
    _knekkeTre, Part('Brunost, uspesifisert', 'brunost', 20), _egg, _skyr
  ], 'Ha brunost på noen av knekkebrødene og egg på resten. Spis skyr ved siden av.'),
  Dish(Slot.breakfast, 'Yoghurt med pære og valnøtter',
      [_yoghurt, _paere, _havre, _nott],
      'Skjær pæren i biter og bland alt i en skål.'),
  Dish(Slot.breakfast, 'Skyr med jordbær og solsikkefrø',
      [_skyr, _jordbar, _havre, _solsikke],
      'Rist havregryn og frø i en tørr panne og strø dem over skyr og bær.'),
  Dish(Slot.breakfast, 'Rundstykke med kalkun og ost',
      [_rundstykke, _kalkun, _lettost, _paprika, _eple],
      'Del rundstykket og legg på kalkun, ost og paprika. Spis eplet til.'),

  Dish(Slot.lunch, 'Pitabrød med kylling og yoghurtsaus',
      [_pita, _kylling, _agurk, _tomat, _romme],
      'Rør yoghurten med hvitløk og litt salt. Varm pitabrødet og fyll det med alt sammen.'),
  Dish(Slot.lunch, 'Rugbrød med roastbiff og rødbeter', [
    _rugbrod, _roastbiff, Part('Rødbeter, syltede', 'syltede rødbeter', 40),
    _egg
  ], 'Legg roastbiff, egg og rødbeter på rugbrødet.'),
  Dish(Slot.lunch, 'Fiskesuppe med torsk og brød', [
    Part('Fiskesuppe, med hvit fisk, hjemmelaget', 'fiskesuppe', 300),
    Part('Torsk, filet, ovnsstekt', 'torsk', 90, main: true),
    _brod
  ], 'Kok suppe av fiskekraft, melk og grønnsaker. La torsk i biter trekke i suppa de siste 5 minuttene.'),
  Dish(Slot.lunch, 'Kyllingsalat med mango og ris',
      [_kylling, _ris, _mango, _paprika, _spinat],
      'Bruk gjerne ris fra dagen før. Bland alt med limesaft.'),
  Dish(Slot.lunch, 'Bulgursalat med kylling',
      [_kylling, _bulgur, _tomat, _agurk, _olje],
      'Bland bulgur med hakket tomat, agurk, persille og sitron. Legg kyllingen på toppen.'),
  Dish(Slot.lunch, 'Tomatsuppe med egg og brød',
      [_hakket, _lok, _gulrot, _egg, _brod, _cottage],
      'Fres løk og gulrot, ha i tomat og litt vann og kok i 15 minutter. Kjør suppa glatt og ha egg i.'),
  Dish(Slot.lunch, 'Wrap med røkelaks og kremost', [
    _lefse, Part('Laks, røkt', 'røkelaks', 70, main: true),
    Part('Kremost, naturell', 'kremost', 25), _agurk, _spinat, _skyr
  ], 'Smør kremost på lefsen, legg på laks og grønt og rull den sammen. Spis skyr til.'),
  Dish(Slot.lunch, 'Couscoussalat med kikerter og fetaost', [
    _couscous, _kikerter, Part('Feta, ost med geitmelk', 'fetaost', 25),
    _cottage, _paprika, _agurk
  ], 'Bland alt i en stor skål med sitron og mynte.'),
  Dish(Slot.lunch, 'Tunfisksalat med poteter og egg',
      [_tunfisk, _egg, _potet, _tomat, _olivener, _olje],
      'Skjær kalde poteter i skiver og bland alt med olje og litt eddik.'),
  Dish(Slot.lunch, 'Omelett med skinke og grovt brød',
      [Part('Egg, rå', 'egg', 168, main: true, piece: 56), _brodEn, _skinke, _paprika, _melk],
      'Stek paprika og skinke lett, hell over eggene og stek til de har satt seg.'),
  Dish(Slot.lunch, 'Risnudelsalat med reker',
      [_reker, _risnudler, _agurk, _gulrotRaa, _olje],
      'Skyll nudlene kalde. Bland alt med lime, chili og litt soyasaus.'),
  Dish(Slot.lunch, 'Eggesalat på rugbrød',
      [_rugbrod, _egg, _romme, _agurk, _kvarg],
      'Mos eggene med gresk yoghurt, sennep og gressløk. Spis kvarg med litt frukt til.'),
  Dish(Slot.lunch, 'Grovt brød med krabbe og egg', [
    _brod, Part('Krabbe, naturell, hermetisk', 'krabbekjøtt', 80, main: true),
    _egg, _agurk, _romme
  ], 'Legg krabbe, egg og agurk på brødet med litt gresk yoghurt og sitron.'),

  Dish(Slot.snack, 'Kvarg med jordbær', [_kvarg, _jordbar, _mandler],
      'Mos halvparten av bærene inn i kvargen, og ha resten på toppen.'),
  Dish(Slot.snack, 'Pære med cottage cheese', [_paere, _cottage, _nott],
      'Del pæren i båter og ha på cottage cheese og nøtter.'),
  Dish(Slot.snack, 'Skyr med mango', [_skyr, _mango, _mandler],
      'Frossen mango er like god. La den tine litt først.'),
  Dish(Slot.snack, 'Riskaker med egg og tomat', [
    Part('Riskaker, usaltet', 'riskake', 16, piece: 8, many: 'riskaker'),
    _egg, _tomat
  ], 'Legg egg og tomat i skiver på riskakene.'),
  Dish(Slot.snack, 'Knekkebrød med ost og druer', [
    _knekke, _lettost, Part('Drue, rå', 'druer', 80)
  ], 'Legg ost på knekkebrødene og spis druene til.'),
  Dish(Slot.snack, 'Yoghurt med pistasjnøtter', [
    _yoghurt, Part('Pistasjnøtter', 'pistasjnøtter', 15), _bringebar
  ], 'Hakk nøttene grovt og strø dem over yoghurt og bær.'),
  Dish(Slot.snack, 'Kiwi og kokt egg', [_kiwi, _egg, _knekke],
      'Enkelt å ta med. Kok gjerne flere egg på en gang.'),
  Dish(Slot.snack, 'Roastbiff på knekkebrød', [_knekke, _roastbiff, _agurk],
      'Legg roastbiff og agurk på knekkebrødene.'),

  Dish(Slot.dinner, 'Fårikål med poteter', [
    Part('Fårikål, av lammekjøtt', 'fårikål', 380, main: true), _potet
  ], 'Legg lammekjøtt og kål lagvis med hel pepper. Kok på svak varme i 2–3 timer til kjøttet er mørt.'),
  Dish(Slot.dinner, 'Kjøttkaker med poteter og erter', [
    Part('Kjøttkaker, kjøpt', 'kjøttkaker', 170, main: true), _potet, _erter,
    _gulrot, Part('Brun saus, av blokk', 'brun saus', 80, fixed: true)
  ], 'Brun kjøttkakene og la dem trekke ferdig i sausen. Server med poteter og grønnsaker.'),
  Dish(Slot.dinner, 'Lapskaus med flatbrød', [
    Part('Lapskaus, lys, storfekjøtt', 'lapskaus', 450, main: true),
    Part('Flatbrød, kjøpt', 'flatbrød', 25, fixed: true), _potet, _melk
  ], 'Kok storfekjøtt mørt. Ha i poteter, gulrot og kålrot i terninger og kok til alt er mykt.'),
  Dish(Slot.dinner, 'Hønsefrikassé med ris', [
    Part('Høne, filet, kokt', 'kokt høne', 130, main: true),
    Part('Hvit saus, hjemmelaget', 'hvit saus', 100, fixed: true), _gulrot,
    _erter, _ris
  ], 'Kok høne eller kylling mør. Lag saus av kraften og melk, og vend inn kjøtt og grønnsaker.'),
  Dish(Slot.dinner, 'Steinbit med poteter og erter', [
    Part('Steinbit, kokt', 'steinbit', 170, main: true), _potet, _erter,
    _gulrot, _smor
  ], 'Stek fisken 3–4 minutter på hver side, eller la den trekke i lettsaltet vann.'),
  Dish(Slot.dinner, 'Kveite med agurksalat', [
    Part('Kveite, skiver, kokt', 'kokt kveite', 160, main: true), _potet,
    Part('Agurksalat', 'agurksalat', 100), _romme
  ], 'La kveita trekke i lettsaltet vann i 8–10 minutter. Server med poteter og agurksalat.'),
  Dish(Slot.dinner, 'Fiskegrateng med gulrotsalat', [
    Part('Fiskegrateng, med egg og makaroni, ovnsstekt', 'fiskegrateng', 320,
        main: true),
    _gulrotRaa, _potet
  ], 'Lag hvit saus, vend inn makaroni, fisk og egg og stek på 200 grader i 35 minutter. Riv gulroten.'),
  Dish(Slot.dinner, 'Hjemmelaget pizza med skinke', [
    Part('Pizza, skinke, hjemmelaget', 'pizza', 300, main: true), _tomat,
    _agurk, _spinat
  ], 'Kjevle deigen tynt og ha på tomatsaus, skinke og ost. Stek på 250 grader i 10–12 minutter. Lag salat til.'),
  Dish(Slot.dinner, 'Lasagne med salat', [
    Part('Lasagne, med kjøttdeig', 'lasagne', 350, main: true), _tomat,
    _agurk, _spinat
  ], 'Legg kjøttsaus, hvit saus og lasagneplater lagvis. Stek på 200 grader i 40 minutter.'),
  Dish(Slot.dinner, 'Kyllingboller med spagetti', [
    Part('Kjøttboller, kalkun og kylling', 'kyllingboller', 200, main: true),
    _pasta,
    _hakket, _lok, _spinat
  ], 'Stek bollene gjennom og la dem trekke i tomatsaus med løk og hvitløk i 10 minutter.'),
  Dish(Slot.dinner, 'Kalkunboller i tomatsaus med ris', [
    Part('Kjøttboller, kalkun og kylling', 'kalkunboller', 200, main: true),
    _hakket, _paprika, _ris
  ], 'La bollene koke i tomatsaus med paprika i 10 minutter. Server med ris.'),
  Dish(Slot.dinner, 'Kyllingburger med søtpotet',
      [_kyllingdeig, _sotpotet, _tomat, _spinat, _romme],
      'Form deigen til burgere og stek dem til de er gjennomstekt. Bak søtpotet i båter på 200 grader i 30 minutter.'),
  Dish(Slot.dinner, 'Hjemmelaget hamburger', [
    _deig, _rundstykke, _lettost, _tomat, _lok, _agurk, _romme
  ], 'Form deigen til burgere og stek dem gjennom. Legg dem i rundstykket med ost og grønnsaker.'),
  Dish(Slot.dinner, 'Kyllingpølser med potetmos', [
    Part('Grillpølse, kalkun og kylling', 'grillpølser av kylling og kalkun',
        150, main: true),
    Part('Potetmos, potetstappe, hjemmelaget', 'hjemmelaget potetmos', 200),
    _gulrot, _brokkoli
  ], 'Varm pølsene i vann som ikke koker, eller stek dem. Server med potetmos og grønnsaker.'),
  Dish(Slot.dinner, 'Karbonader med løk og poteter', [
    Part('Karbonader, kjøpt', 'karbonader', 160, main: true),
    Part('Løk, kokt', 'myk løk', 80), _potet, _erter
  ], 'Stek karbonadene gjennom og fres løken til den er myk og gyllen.'),
  Dish(Slot.dinner, 'Elgstek med rosenkål og tyttebær', [
    _elg, _potet, _rosenkal,
    Part('Tyttebærsyltetøy', 'tyttebærsyltetøy', 20, fixed: true),
    Part('Brun saus, av blokk', 'brun saus', 80, fixed: true)
  ], 'Stek på 125 grader til kjernen er omtrent 65 grader. La steken hvile i 15 minutter før du skjærer.'),
  Dish(Slot.dinner, 'Lammestek med poteter og brokkoli', [
    Part('Lam, lårstek, ovnsstekt', 'stekt lammelår', 130, main: true),
    _potet, _brokkoli, _gulrot
  ], 'Gni steken inn med hvitløk og rosmarin. Stek på 125 grader til kjernen er omtrent 65 grader.'),
  Dish(Slot.dinner, 'Svinekjøtt i karri med ris', [
    Part('Svin, ytrefilet, stekt uten fett', 'stekt svinekjøtt', 130,
        main: true),
    _kokosLett, _paprika, _lok, _ris
  ], 'Brun kjøttet i strimler. Ha i grønnsaker, karri og kokosmelk og kok i 10 minutter.'),
  Dish(Slot.dinner, 'Biffwok med nudler',
      [_biff, _nudler, _wok, _soyasaus, _olje],
      'Stek biffstrimlene raskt på høy varme og ta dem ut. Stek grønnsakene og vend alt sammen.'),
  Dish(Slot.dinner, 'Kylling tikka masala med ris', [
    _kylling, _hakket, _lok, _ris, _romme
  ], 'Brun kyllingen med løk og krydder. Ha i tomat, kok i 15 minutter og rør inn yoghurten til slutt.'),
  Dish(Slot.dinner, 'Kylling i karri med mango',
      [_kylling, _kokosLett, _mango, _paprika, _ris],
      'Stek kyllingen med karri, ha i kokosmelk og paprika og kok til kyllingen er gjennomstekt. Mango til slutt.'),
  Dish(Slot.dinner, 'Blåskjell i tomat med spagetti', [
    Part('Blåskjell, dampet', 'blåskjell uten skall', 160, main: true),
    _pasta, _hakket, _lok, _olje
  ], 'Kast skjell som ikke lukker seg når du banker på dem. Damp resten til de åpner seg, og kast dem som ikke gjør det.'),
  Dish(Slot.dinner, 'Sei med purre og poteter', [
    Part('Sei, kokt', 'kokt sei', 180, main: true), _purre, _potet, _gulrot,
    _smor
  ], 'Fres purren myk. Legg seien oppå, ha på litt vann og la den dampe under lokk i 8 minutter.'),
  Dish(Slot.dinner, 'Lakseskål med ris og avokado', [
    _laks, _ris, _avokado, _agurk,
    Part('Edamamebønner, soyabønner, fryst', 'edamamebønner', 40), _soyasaus
  ], 'Legg alt i en skål og ha over soyasaus og sesamfrø.'),
  Dish(Slot.dinner, 'Egg i tomatsaus med brød', [
    Part('Egg, rå', 'egg', 168, main: true, piece: 56), _hakket, _paprika,
    _lok, _cottage, _brod, _olje
  ], 'Kok tomat, paprika, løk og spisskummen i 10 minutter. Knekk i eggene og la dem stivne under lokk.'),
  Dish(Slot.dinner, 'Bygg med kylling og sopp', [
    _kylling, Part('Byggryn, kokt', 'kokt bygg', 200), _sopp, _lok, _lettost
  ], 'Kok bygget i buljong. Stek sopp, løk og kylling og rør alt sammen med osten.'),
  Dish(Slot.dinner, 'Ravioli med tomat og cottage cheese', [
    Part('Pasta, fersk med ost, ravioli, kokt', 'kokt ravioli', 220),
    _hakket, _spinat, _cottage
  ], 'Kok tomat med hvitløk og basilikum i 10 minutter. Vend inn raviolien og ha cottage cheese på toppen.'),
  Dish(Slot.dinner, 'Vegetarlasagne med salat', [
    Part('Vegetarlasagne, hjemmelaget', 'vegetarlasagne', 350, main: true),
    _cottage, _tomat, _agurk
  ], 'Legg grønnsakssaus, hvit saus og plater lagvis. Stek på 200 grader i 40 minutter.'),
  Dish(Slot.dinner, 'Halloumi med bulgur og paprika', [
    Part('Halloumi, ost', 'halloumi', 90, main: true), _bulgur, _paprika,
    _tomat, _yoghurt
  ], 'Stek osten i skiver til den er gyllen på begge sider. Server med bulgur, grønnsaker og yoghurt.'),
  Dish(Slot.dinner, 'Rødspette med poteter og gulrot', [
    Part('Rødspette, filet, kokt', 'rødspette', 180, main: true), _potet,
    _gulrot, _smor
  ], 'Stek fisken 2 minutter på hver side. Server med smeltet smør og sitron.'),
  Dish(Slot.dinner, 'Fiskepudding med poteter og gulrot', [
    Part('Fiskepudding', 'fiskepudding', 250, main: true), _potet, _gulrot,
    Part('Hvit saus, hjemmelaget', 'hvit saus', 80, fixed: true)
  ], 'Stek puddingen i skiver til den er gyllen. Server med hvit saus med litt karri eller reker i.'),
  Dish(Slot.dinner, 'Taco med kylling og ris',
      [_kyllingdeig, _ris, _salsa, _mais, _paprika, _romme],
      'Stek deigen med tacokrydder. Legg ris, kylling og grønnsaker i en skål.'),
  Dish(Slot.dinner, 'Laks med couscous og squash',
      [_laks, _couscous, _squash, _tomat, _romme],
      'Stek laksen på 180 grader i 15 minutter. Stek squashen raskt og bland den i couscousen.'),

  Dish(Slot.evening, 'Kvarg med bringebær', [_kvarg, _bringebar, _solsikke],
      'Rør kvargen myk og ha bær og frø over.'),
  Dish(Slot.evening, 'Rugbrød med egg og agurk',
      [_rugbrodEn, _egg, _agurk], 'Legg egg og agurk i skiver på rugbrødet.'),
  Dish(Slot.evening, 'Knekkebrød med roastbiff',
      [_knekke, _roastbiff, _agurk, _melk],
      'Legg på roastbiff og agurk, og drikk et glass melk til.'),
  Dish(Slot.evening, 'Skive med leverpostei og agurk',
      [_brodEn, _leverpostei, _agurk, _skyr],
      'Smør leverpostei på brødet og legg på agurk. Spis skyr til.'),
  Dish(Slot.evening, 'Knekkebrød med cottage cheese og tomat',
      [_knekke, _cottage, _tomat],
      'Ha cottage cheese og tomat på knekkebrødene, og litt pepper over.'),
  Dish(Slot.evening, 'Skive med røkelaks', [
    _brodEn, Part('Laks, røkt', 'røkelaks', 50, main: true), _agurk, _melk
  ], 'Legg laks og agurk på brødet, og drikk et glass melk til.'),
  Dish(Slot.evening, 'Yoghurt med pære', [_yoghurt, _paere, _mandler],
      'Skjær pæren i biter og strø mandler over.'),
  Dish(Slot.evening, 'Kvarg med kiwi', [_kvarg, _kiwi, _havre],
      'Ha kiwi og litt havregryn over kvargen.'),
];

const _gulrotRaa = Part('Gulrot, norsk, rå', 'gulrot', 100);

// ---- Lavkarbo ----

const _moreLowCarb = <Dish>[
  Dish(Slot.breakfast, 'Speilegg med skinke', [_speilegg, _skinke, _ost, _agurk],
      'Stek skinken lett, legg på osten og server med speilegg.'),
  Dish(Slot.breakfast, 'Omelett med reker', [
    _raaEgg, Part('Reker, kokt', 'reker', 60, main: true), _spinat, _smor
  ], 'Stek eggene i smør og vend inn reker og spinat til slutt.'),
  Dish(Slot.breakfast, 'Eggerøre med roastbiff', [
    Part('Eggerøre, stekt uten fett', 'eggerøre', 130, main: true),
    Part('Roastbiff, skiver', 'roastbiff', 40, main: true), _avokado
  ], 'Rør eggene på svak varme. Legg roastbiff og avokado ved siden av.'),
  Dish(Slot.lunch, 'Roastbiff med eggesalat',
      [_roastbiff, _egg, _majones, _agurk, _spinat],
      'Mos eggene med majones og litt sennep. Rull salaten inn i roastbiffen.'),
  Dish(Slot.lunch, 'Biffsalat med fetaost',
      [_biff, _feta, _spinat, _agurk, _oliven],
      'Bruk gjerne biff fra dagen før. Skjær den tynt og bland alt.'),
  Dish(Slot.lunch, 'Krabbesalat med avokado', [
    Part('Krabbe, naturell, hermetisk', 'krabbekjøtt', 110, main: true),
    _avokado, _majones, _agurk
  ], 'Bland krabbe, avokado og majones med sitron og dill.'),
  Dish(Slot.lunch, 'Kylling med mozzarella',
      [_kylling, Part('Mozzarella, norsk', 'mozzarella', 35), _spinat, _oliven],
      'Legg osten på varm kylling så den smelter. Server på spinat med olivenolje.'),
  Dish(Slot.snack, 'Roastbiffruller med kremost',
      [_roastbiff, _kremost, _agurk],
      'Smør kremost på roastbiffen, legg på agurk og rull sammen.'),
  Dish(Slot.snack, 'Avokado med cottage cheese', [_cottage, _avokado],
      'Del avokadoen i to og fyll den med cottage cheese.'),
  Dish(Slot.dinner, 'Lammekoteletter med rosenkål', [
    Part('Lam, kotelett, stekt uten fett', 'stekt lammekotelett', 140,
        main: true),
    _rosenkal, _smorMye
  ], 'Stek kotelettene 3–4 minutter på hver side. Vend rosenkålen i smør.'),
  Dish(Slot.dinner, 'Kveite med asparges', [
    Part('Kveite, skiver, kokt', 'kokt kveite', 170, main: true),
    Part('Asparges, hermetisk, avrent', 'asparges', 120), _smorMye
  ], 'La kveita trekke i lettsaltet vann i 8–10 minutter. Ha smeltet smør over.'),
  Dish(Slot.dinner, 'Kyllingdeig med hodekål',
      [_kyllingdeig, Part('Hodekål, kokt', 'kokt hodekål', 130), _smorMye, _ost],
      'Stek deigen gjennom, ha i strimlet kål og la den bli myk. Ha ost på toppen.'),
  Dish(Slot.dinner, 'Svinefilet med sopp og fløte', [
    Part('Svin, indrefilet, stekt uten fett', 'stekt svinefilet', 140,
        main: true),
    _sopp, Part('Kremfløte, 37 % fett', 'kremfløte', 50), _spinat
  ], 'Stek kjøttet i skiver til det er gjennomstekt. Ha i sopp og fløte og la det småkoke i 5 minutter.'),
  Dish(Slot.dinner, 'Elgstek med fløtesaus',
      [_elg, Part('Kremfløte, 37 % fett', 'kremfløte', 50), _brokkoli, _smor],
      'Kok fløte og stekesjy til en saus. Server med brokkoli.'),
  Dish(Slot.dinner, 'Laks med pesto og spinat', [
    _laks, Part('Pesto, grønn, kjøpt', 'grønn pesto', 15, fixed: true),
    Part('Spinat, rå', 'spinat', 80), _oliven
  ], 'Smør pesto på laksen og stek på 180 grader i 15 minutter. Fres spinaten raskt.'),
  Dish(Slot.dinner, 'Biff med stekt sopp', [_biff, _sopp, _smorMye, _spinat],
      'Stek biffen 2–3 minutter på hver side og la den hvile. Stek soppen i smør.'),
  Dish(Slot.evening, 'Skinke med ost', [_skinke, _ost, _gronnPaprika],
      'Rull osten inn i skinken og spis paprika til.'),
  Dish(Slot.evening, 'Kokte egg med avokado', [_egg, _avokado],
      'Del eggene og avokadoen i to og ha på litt salt.'),
];

// ---- Middelhavsmat ----

const _moreMed = <Dish>[
  Dish(Slot.breakfast, 'Yoghurt med pistasj og jordbær', [
    _yoghurt, Part('Pistasjnøtter', 'pistasjnøtter', 15), _jordbar, _havre
  ], 'Hakk nøttene grovt og ha alt over yoghurten.'),
  Dish(Slot.lunch, 'Gresk salat med kylling', [
    _kylling, _feta, _olivener, _tomat, _agurk, _brod, _oliven
  ], 'Skjær grønnsakene i store biter. Ha på fetaost, oliven og olivenolje.'),
  Dish(Slot.lunch, 'Bulgursalat med kikerter',
      [_kikerter, _bulgur, _feta, _tomat, _agurk, _oliven],
      'Bland alt med mye persille, mynte og sitron.'),
  Dish(Slot.dinner, 'Laks med linser og spinat',
      [_laks, Part('Linser, grønne, kokt', 'kokte linser', 150), _spinat, _tomat, _oliven],
      'Varm linsene med hvitløk og tomat, og vend inn spinaten. Legg laksen på toppen.'),
  Dish(Slot.dinner, 'Lam med couscous og yoghurt', [
    Part('Lam, mørbrad, stekt uten fett', 'stekt lammekjøtt', 120, main: true),
    _couscous, _paprika, _squash, _romme, _oliven
  ], 'Stek kjøttet og la det hvile. Stek grønnsakene i olivenolje og bland dem i couscousen.'),
  Dish(Slot.snack, 'Pistasjnøtter og pære', [
    _yoghurt, Part('Pistasjnøtter', 'pistasjnøtter', 15), _paere
  ], 'Spis pære og nøtter med yoghurt til.'),
];

// ---- Vegan ----

const _moreVegan = <Dish>[
  Dish(Slot.breakfast, 'Overnattsgrøt med soyamelk og eple',
      [_havre, _soyamelk, _gresskar, _eple],
      'Rør sammen havregryn, soyamelk og revet eple om kvelden. Ha kjerner over om morgenen.'),
  Dish(Slot.breakfast, 'Rugbrød med hummus og tomat',
      [_rugbrod, _hummusMain, _roktTofu, _tomat],
      'Smør hummus på rugbrødet og legg på tofu og tomat.'),
  Dish(Slot.lunch, 'Linsesalat med bulgur',
      [_linser, _bulgur, _tomat, _agurk, _oliven],
      'Bland alt med persille, sitron og olivenolje.'),
  Dish(Slot.lunch, 'Risnudelsalat med tofu',
      [_tofu, _risnudler, _gulrotRaa, _agurk, _soyasaus],
      'Stek tofuen sprø. Bland alt med lime og chili.'),
  Dish(Slot.lunch, 'Pitabrød med falafel',
      [_falafel, _pita, _tomat, _agurk, _hummus],
      'Varm pitabrødet og fyll det med falafel, grønnsaker og hummus.'),
  Dish(Slot.snack, 'Pære og peanøtter', [
    Part('Peanøtter', 'peanøtter', 25, main: true), _paere
  ], 'Enkelt å ta med på jobb eller tur.'),
  Dish(Slot.snack, 'Riskaker med hummus', [
    Part('Riskaker, usaltet', 'riskake', 24,
        piece: 8, many: 'riskaker', fixed: true),
    _hummusMain, _paprika
  ], 'Smør hummus på riskakene og legg på paprika.'),
  Dish(Slot.dinner, 'Tofu tikka masala med ris',
      [_tofu, _hakket, _lok, _kokosLett, _ris],
      'Stek tofuen sprø. Kok tomat, løk, krydder og kokosmelk i 15 minutter og vend inn tofuen.'),
  Dish(Slot.dinner, 'Spagetti med linsesaus',
      [_linser, _pasta, _hakket, _lok, _gulrot, _olje],
      'Fres løk og gulrot, ha i tomat og linser og kok i 20 minutter.'),
  Dish(Slot.dinner, 'Quinoagryte med svarte bønner', [
    Part('Svarte bønner, hermetisk', 'svarte bønner', 220, main: true),
    _quinoa, _hakket, _mais, _paprika, _avokado
  ], 'Kok alt unntatt avokado med chili og spisskummen i 15 minutter.'),
  Dish(Slot.dinner, 'Tofu med peanøttsaus og nudler',
      [_tofu, _nudler, _wok, _peanott, _soyasaus],
      'Rør peanøttsmør med soyasaus, lime og varmt vann. Stek tofu og grønnsaker og vend alt sammen.'),
  Dish(Slot.dinner, 'Kikertgryte med søtpotet',
      [_kikerter, _sotpotet, _hakket, _spinat, _olje],
      'Kok kikerter, søtpotet og tomat med karri til søtpoteten er myk. Ha i spinat til slutt.'),
  Dish(Slot.dinner, 'Bygg med sopp og edamame', [
    _edamame, Part('Byggryn, kokt', 'kokt bygg', 200), _sopp, _lok, _olje
  ], 'Kok bygget i grønnsaksbuljong. Stek sopp og løk og vend inn bønnene.'),
  Dish(Slot.evening, 'Soyayoghurt med kiwi',
      [_soyayoghurt, _gresskar, _kiwi, _havre],
      'Ha kiwi, kjerner og havregryn over.'),
  Dish(Slot.evening, 'Knekkebrød med peanøttsmør',
      [_knekke, _peanottMain, _soyamelk],
      'Smør peanøttsmør på knekkebrødene og drikk soyamelk til.'),
];
