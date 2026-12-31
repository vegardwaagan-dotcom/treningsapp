# Treningsappen

Styrketreningslogg for Android på norsk. Virker uten konto, og alt unntatt kart, oppslag av nye strekkoder og oppdateringer virker uten nett.

- Ferdige programmer og egne programmer, blant annet helkropp tre dager i uka
- RYP (Release YOUR Potential) med fire varianter: vekter for alle 18 øktene regnes ut fra starttesten, med oppvarming, droppsett, hvileuke og neste runde
- 8-ukersprogram: starttest på 10 reps, og arbeidsvekt for 3 × 12 regnes ut (minus 15 %) og øker med omtrent 2,5 % i uka
- Hviletimer som varsler når skjermen er låst
- Over 300 øvelser med video eller tegning
- Turer med GPS: gåtur, jogging, løpetur, fjelltur, sykkeltur og skitur. Ruten tegnes på kartet, og strekningene med høyere fart får en annen farge. Virker med skjermen av, og kan kombineres med intervallklokke
- Historikk, rekorder og grafer
- Fire faner: Hjem (dagen i dag), Trening, Mat og Helse
- Matvarer: over 2000 matvarer med filtre for kalorier, karbohydrat og protein som kan kombineres
- Matdagbok: før det du spiser, og se protein, karbohydrat, fett, fiber og salt i en sirkel
- Faste fra 12 timer til en uke, med råd om drikke og salt og påminnelser underveis
- Vekt, fettprosent, muskler, vann og bein fra Garmin-vekt (Index S2) via Garmin Connect, med din egen personlige nøkkel
- Samsung Health via Health Connect: velg selv hvilke av 28 funksjoner som vises (skritt, søvn, puls, blodtrykk og mer), og om økter, mat, drikke og vekt skal sendes tilbake. Krever Android 9
- Temaer under Innstillinger: Liquid Glass (mørk og lys) etter iOS 27, og det opprinnelige
- Skann strekkode eller QR-kode på matvarer. Oppslaget trenger nett; lagrede varer virker uten

## Installere

Last ned `Treningsappen.apk` fra siste utgivelse under **Releases**, og åpne den på telefonen.
Senere oppdateringer henter appen selv med knappen **Oppdater**.

## Bygge

```
flutter test
flutter build apk --release
```

Oppdateringer må signeres med samme nøkkel som den installerte appen.

## Matvarer

[Matvaretabellen 2026](https://www.matvaretabellen.no). Mattilsynet. CC BY 4.0. Utvalget lages med `tool/foods.py`.

Varer fra butikken (`assets/varer.json`) er et utvalg fra [Open Food Facts](https://world.openfoodfacts.org) laget med `tool/products.py`. Fila deles under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

Varer som ikke følger med, slås opp i [Open Food Facts](https://world.openfoodfacts.org) (ODbL). Bare strekkoden sendes.

## Kart

Topografisk norgeskart © [Kartverket](https://www.kartverket.no), CC BY 4.0. Dekker Norge. Kartet hentes over nett for området som vises, og det du har sett, lagres på telefonen. Ruten tas opp uten nett og sendes ikke til Kartverket.

## Bilder og video

Videoer fra wger.de (Goulart) og tegninger fra Everkinetic, begge CC BY-SA 4.0. Se [assets/KILDER.md](assets/KILDER.md).
