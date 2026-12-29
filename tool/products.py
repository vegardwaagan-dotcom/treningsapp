"""Lager assets/varer.json av Open Food Facts (ODbL 1.0).

Hent en.openfoodfacts.org.products.csv.gz fra https://world.openfoodfacts.org/data
og ta vare på overskriften og linjene som har en:norway eller en strekkode på 70.
Bruk: python3 -I tool/products.py <fila.tsv>

Bare varer med norsk strekkode eller et kjent merke, og tall som går opp, blir med.
"""
import csv
import json
import pathlib
import re
import sys

csv.field_size_limit(10**9)
root = pathlib.Path(__file__).parent.parent
official = {f[0].lower() for f in json.loads((root / "assets/mat.json").read_text())["foods"]}
pics = {p.stem for p in (root / "assets/food").glob("*.webp")}

# Kategori hos Open Food Facts -> bilde. Den siste som treffer, er den mest presise.
CATS = {k: v for v, ks in {
    "melk": "milks whole-milks semi-skimmed-milks skimmed-milks", "yoghurt": "yogurts", "skyr": "skyrs",
    "gulost": "goudas hard-cheeses jarlsberg", "brunost": "brunost brown-cheeses", "kremost": "cream-cheeses",
    "feta": "fetas", "mozzarella": "mozzarella", "parmesan": "parmigiano-reggiano", "cottage": "cottage-cheeses",
    "smor": "butters", "margarin": "margarines", "flote": "creams", "iskrem": "ice-creams",
    "egg": "eggs chicken-eggs", "brod": "breads", "knekkebrod": "crispbreads", "lefse": "lefse", "loff": "white-breads",
    "rundstykke": "bread-rolls", "baguette": "baguettes", "lompe": "lompe", "havregryn": "oat-flakes rolled-oats",
    "musli": "mueslis", "cornflakes": "corn-flakes", "mel": "flours", "pasta": "pastas", "ris": "rices",
    "nudler": "noodles", "pizza": "pizzas", "polse": "sausages", "salami": "salamis", "bacon": "bacon",
    "skinke": "hams", "spekeskinke": "dried-hams", "leverpostei": "liver-pates", "kylling": "chicken-breasts",
    "kjottdeig": "ground-meats ground-beef-meats", "laks": "salmons", "roykelaks": "smoked-salmons", "orret": "trouts",
    "torsk": "cods", "tunfisk": "tunas", "makrell": "mackerels", "sild": "herrings", "reker": "shrimps",
    "fiskekaker": "fish-cakes", "kaviar": "fish-roe-spreads", "chips": "crisps potato-crisps", "popcorn": "popcorn",
    "nachos": "tortilla-chips", "sjokolade": "chocolates milk-chocolates dark-chocolates chocolate-candies",
    "kjeks": "biscuits", "godteri": "candies gummi-candies", "syltetoy": "jams", "honning": "honeys",
    "peanottsmor": "peanut-butters", "peanott": "peanuts", "mandler": "almonds", "cashew": "cashew-nuts",
    "notteblanding": "mixed-nuts", "juice": "fruit-juices", "eplejuice": "apple-juices",
    "appelsin": "oranges", "saft": "syrups", "smoothie": "smoothies", "brus": "sodas", "ol": "beers",
    "kaffe": "coffees", "te": "teas", "vann": "waters mineral-waters", "ketchup": "ketchup", "sennep": "mustards",
    "majones": "mayonnaises", "dressing": "salad-dressings", "pesto": "pestos", "hummus": "hummus",
    "rapsolje": "rapeseed-oils", "olivenolje": "olive-oils", "erter": "peas", "mais": "sweet-corn",
    "kikerter": "chickpeas", "linser": "lentils", "gulrot": "carrots", "tomat": "tomatoes", "eple": "apples",
    "potet": "potatoes", "pommes": "french-fries", "lasagne": "lasagne", "suppe": "soups", "pudding": "puddings",
    "kake": "cakes", "muffins": "muffins", "vafler": "waffles", "falafel": "falafels", "tofu": "tofu",
}.items() for k in ks.split()}
# Slutten på et ord i navnet -> bilde, når varen mangler kategori.
WORDS = {
    "yoghurt": "yoghurt", "skyr": "skyr", "lettmelk": "melk", "helmelk": "melk", "brunost": "brunost",
    "geitost": "brunost", "cottage cheese": "cottage", "smør": None, "peanøttsmør": "peanottsmor", "iskrem": "iskrem",
    "knekkebrød": "knekkebrod", "brød": "brod", "rundstykker": "rundstykke", "pizza": "pizza", "lasagne": "lasagne",
    "grillpølser": "polse", "grillpølse": "polse", "wienerpølser": "polse", "wienerpølse": "polse", "salami": "salami",
    "spekeskinke": "spekeskinke", "leverpostei": "leverpostei", "kjøttdeig": "kjottdeig", "kjøttkaker": "kjottkaker",
    "fiskekaker": "fiskekaker", "fiskeboller": "fiskeboller", "røkelaks": "roykelaks", "makrell i tomat": "makrelltomat",
    "hummus": "hummus", "potetgull": "chips", "melkesjokolade": "sjokolade", "syltetøy": "syltetoy",
    "eplejuice": "eplejuice", "appelsinjuice": "juice", "smoothie": "smoothie", "ketchup": "ketchup",
    "majones": "majones", "müsli": "musli", "havregryn": "havregryn", "coleslaw": "coleslaw", "potetsalat": "potetsalat",
    "hamburgere": "burger", "hamburger": "burger", "nuggets": "nuggets", "falafel": "falafel", "tomatsuppe": "tomatsuppe",
}
missing = {v for v in [*CATS.values(), *WORDS.values()] if v} - pics
assert not missing, missing

DRY = {"knekkebrod", "sjokolade", "chips", "kjeks", "nachos", "mel", "havregryn", "musli", "cornflakes"}
COMPANY = re.compile(r"\b(as|asa|sa|ba|norge|norway|dagligvare|lagerført|direkte|salg|gruppen|foods)\b\.?", re.I)
BRANDS = {
    "nortura g": "Gilde", "nortura p": "Prior", "rema": "REMA 1000", "rema1000": "REMA 1000", "rema 1000": "REMA 1000",
    "xtra": "X-tra", "coop x-tra": "X-tra", "synnøve finden": "Synnøve", "q-meieriene": "Q", "diplom is": "Diplom-Is",
    "hennig olsen": "Hennig-Olsen", "henning olsen": "Hennig-Olsen", "hennig-olsen is": "Hennig-Olsen",
    "sørlandschips": "Sørlandschips", "sørlands chips": "Sørlandschips", "jacobs": "Jacobs Utvalgte",
    "fiske mannen": "Fiskemannen", "prima": "Prima", "folketi": "Folkets", "bama": "BAMA", "yt": "YT", "toro": "Toro", "tine": "Tine",
    "jacobs utvalgte": "Jacobs Utvalgte", "diplom-is": "Diplom-Is", "baxt": "Baxt", "fersk&ferdig": "Fersk & Ferdig",
    "fuel of": "Fuel Of", "rørosmeieriet": "Rørosmeieriet", "røros meieriet": "Rørosmeieriet", "gode hav": "Gode Hav",
}
# Utenlandske strekkoder, men vanlige i norske butikker.
IMPORTED = {b.strip() for b in """freia, marabou, coca-cola, pepsi, fanta, sprite, wasa, philadelphia, barilla, alpro,
    oatly, heinz, kellogg's, nestlé, haribo, snickers, twix, mars, bounty, m&m's, kinder, ferrero, nutella, oreo,
    pringles, red bull, monster energy, ben & jerry's, lipton, knorr, santa maria, old el paso, barebells, nocco,
    urtekram, pågen, polarbrød, cloetta, ahlgrens, toblerone, lotus, hellmann's, uncle ben's, kikkoman, daim, lu,
    tyrrells, doritos, arla, castello, quorn, anamma, daloon, abba, mutti, galbani, zeta, finn crisp, ryvita,
    ritz, tuc, digestive, mcvitie's, fazer, malaco, läkerol, njie, propud, celsius, battery, tropicana,
    kvikk lunsj, melkesjokolade""".split(",")}
# Firmaer og grossister, ikke merker. Merket står som regel i navnet.
SKIP = {"", "unil", "orkla", "orkla confectionery & snacks", "orkla health", "nortura", "r", "ask", "spesialgrossisten",
        "matbørsen", "norgesgruppen", "norgesmøllene", "united bakeries", "lantmannen cerealia", "skyr", "smak",
        "oluf lorentzen", "eurospin", "hindu"}
FOREIGN = re.compile(
    r"(?i:\b(de|du|des|la|le|les|au|aux|avec|sans|pain|lait|fromage|poulet|con|sin|y|el|los|queso|leche|pan|und|mit|ohne|"
    r"die|das|milch|käse|brot|och|från|utan|smak av|mjölk|ost från|kaas|met|zonder|z|ze|bez|ser|chleb|di|al|alla|"
    r"com|sem|pão|leite|queijo|saumon|fumé|eau|jus|noir|hafer|dunkle|schokolade|salmón|noruego|norvégien|aux|"
    r"galletas|biscotti|formaggio|jambon|beurre|yaourt|nature|crackers? au)\b)|[ãõñßçĀ-ſ]"
    r"|[^\x00-ɏ–—’‘“”…®™•€°]")


def num(r, k, top):
    try:
        v = float(r[k])
    except ValueError:
        return None
    return v if 0 <= v <= top else None


def tidy(v, digits=1):
    if v is None:
        return None
    v = round(v, digits)
    return int(v) if v == int(v) else v


def valid(code):
    d = [int(c) for c in code]
    return (10 - sum(x * (3 if i % 2 else 1) for i, x in enumerate(d[:-1])) % 10) % 10 == d[-1]


def brand_of(r):
    for b in r["brands"].split(","):
        b = re.sub(r"\(.*?\)", "", b)
        b = re.sub(r"\s+", " ", COMPANY.sub("", b)).strip(" .-")
        low = b.lower()
        if low in BRANDS:
            return BRANDS[low]
        if low not in SKIP and 2 <= len(b) <= 24 and not FOREIGN.search(b):
            return b.capitalize() if b.islower() else b.title() if b.isupper() and len(b) > 4 else b
    return ""


SIZE = re.compile(r"\s*[,(]?\s*(?:ca\.?\s*)?(?:\d+\s*[x×*]\s*)?\d+(?:[.,]\d+)?\s*(?:kg|g|gr|gram|l|dl|cl|ml|stk|pk|pakning)\b\.?\)?", re.I)


def name_of(r, brand):
    raw = r["product_name"].replace("&quot;", "").replace("&amp;", "&").replace('"', "")
    n = SIZE.sub(" ", raw)
    n = re.sub(r"\s+", " ", re.sub(r"[®™*_]", "", n)).strip(" ,.-–&/")
    if n.isupper() or n.islower():
        n = n.capitalize()
    n = n[:1].upper() + n[1:]
    low, b = n.lower(), brand.lower()
    if b and low.startswith(b + " ") and len(n) - len(b) > 4:
        n = n[len(b):].strip(" ,-–")
        n = n[:1].upper() + n[1:]
        low = n.lower()
    if len(re.sub("[^a-zæøå]", "", low)) < 3:
        return ""
    if low == b or not b:
        return n
    return n if b in low else f"{n}, {brand}"


def pic_of(r, name):
    found = None
    for c in r["categories_tags"].split(","):
        found = CATS.get(c.removeprefix("en:"), found)
    low = name.split(",")[0].lower()
    if "lefse" in low:
        return "lefse" if low.endswith(("lefse", "lefser")) else None
    if found == "saft" and not re.search("saft|sirup", low) or found == "ol" and "cider" in low:
        found = None
    hits = [(len(w), p) for w, p in WORDS.items() if re.search(re.escape(w) + r"\b", low)]
    return max(hits, key=lambda h: h[0])[1] if hits else found


best, dropped, count, codes = {}, {}, {}, set()


def drop(why):
    dropped[why] = dropped.get(why, 0) + 1


for r in csv.DictReader(open(sys.argv[1]), delimiter="\t", quoting=csv.QUOTE_NONE):
    code = r["code"]
    if not re.fullmatch(r"\d{13}", code) or not valid(code):
        continue
    if code[:2] != "70" and ("en:norway" not in r["countries_tags"] or not IMPORTED & {
            b.strip().lower() for b in r["brands"].split(",")}):
        continue
    kcal, p, c, f = (num(r, k + "_100g", t) for k, t in
                     [("energy-kcal", 900), ("proteins", 100), ("carbohydrates", 100), ("fat", 100)])
    if None in (kcal, p, c, f):
        drop("mangler tall")
        continue
    fiber, salt, sat, sugar = (num(r, k + "_100g", 100) for k in ("fiber", "salt", "saturated-fat", "sugars"))
    alcohol = num(r, "alcohol_100g", 100)
    if re.search("sweetener|polyol", r["categories_tags"]) is None:
        if abs(4 * p + 4 * c + 9 * f + 2 * (fiber or 0) + 5.5 * (alcohol or 0) - kcal) > max(15, kcal * .12):
            drop("tallene går ikke opp")
            continue
    if p + c + f > 100.5 or (sat or 0) > f + .2 or (sugar or 0) > c + .2:
        drop("umulige tall")
        continue
    if kcal == 0 and re.search("beverages|waters", r["categories_tags"]) is None:
        drop("null kalorier")
        continue
    brand = brand_of(r)
    name = name_of(r, brand)
    if FOREIGN.search(name):
        drop("annet språk")
        continue
    if not 4 <= len(name) <= 60 or not re.search("[a-zæøå]{3}", name.lower()) or re.search(r"\d{5}|http|test\b", name.lower()):
        drop("uklart navn")
        continue
    if name.lower() in official:
        drop("finnes i Matvaretabellen")
        continue
    serving = num(r, "serving_quantity", 600)
    pack = num(r, "product_quantity", 1000)
    if brand:
        count[brand] = count.get(brand, 0) + 1
    pic = pic_of(r, name)
    if pic in DRY and kcal < 250:  # Tallene gjelder nok en skive eller porsjon.
        drop("for lite til å være per 100 g")
        continue
    row = [code, name, tidy(kcal, 0), tidy(p), tidy(c), tidy(f), tidy(fiber), tidy(salt, 2),
           tidy(serving) if serving and serving >= 2 and serving != 100 else None, pic, tidy(sat), tidy(sugar),
           tidy(pack) if pack and pack >= 10 and pack != serving else None]
    rank = (float(r["unique_scans_n"] or 0), fiber is not None, r["last_modified_datetime"])
    key = re.sub(r"[^a-zæøå0-9]", "", name.lower())
    if key in best:
        drop("dublett")
    if code in codes:
        continue
    codes.add(code)
    if key not in best or rank > best[key][0]:
        best[key] = (rank, row, brand)

# Uten merke er «Burger» til liten nytte. Merket kan stå bare i navnet.
known = re.compile(r"\b(" + "|".join(re.escape(b) for b, n in count.items() if n >= 5) + r")\b", re.I)
kept = [(row, brand) for _, row, brand in best.values() if brand or known.search(row[1])]
print(len(best) - len(kept), "uten merke")
foods = sorted((row for row, _ in kept),
               key=lambda x: x[1].lower().translate(str.maketrans({"æ": "{", "ø": "|", "å": "}"})))
out = root / "assets/varer.json"
out.write_text('{"foods":[\n' + ",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in foods) + "\n]}\n")
print(len(foods), "varer,", sum(x[9] is not None for x in foods), "med bilde,", out.stat().st_size, "byte")
print(dropped)
