"""Lager assets/mat.json av Matvaretabellen (Mattilsynet, CC BY 4.0).

Hent først https://www.matvaretabellen.no/api/nb/foods.json og food-groups.json.
Bruk: python3 -I tool/foods.py <mappe med de to filene>
"""
import json
import pathlib
import sys

src = pathlib.Path(sys.argv[1])
groups = {g["foodGroupId"]: g for g in json.loads((src / "food-groups.json").read_text())["foodGroups"]}
top = [g for g in groups.values() if "parentId" not in g]


def root(i):
    while "parentId" in groups[i]:
        i = groups[i]["parentId"]
    return i


def num(v):
    return int(v) if v is not None and v == int(v) else v


foods = []
for f in json.loads((src / "foods.json").read_text())["foods"]:
    c = {x["nutrientId"]: x for x in f["constituents"]}
    row = [f["foodName"].strip(), [g["foodGroupId"] for g in top].index(root(f["foodGroupId"])),
           num(f.get("calories", {}).get("quantity"))]
    for k in ("Protein", "Karbo", "Fett", "Fiber", "NaCl"):
        q = c.get(k, {})
        assert q.get("unit") in ("g", None), f["foodName"]
        row.append(num(q.get("quantity")))
    portions = []
    for p in f["portions"]:
        assert p["unit"] == "g", f["foodName"]
        portions.append([p["portionName"].strip(), num(p["quantity"])])
    row += [portions, " ".join(f.get("searchKeywords", []))]
    for k in ("Mettet", "Mono+Di", "Omega-3"):
        q = c.get(k, {})
        assert q.get("unit") in ("g", None), f["foodName"]
        row.append(num(q.get("quantity")))
    foods.append(row)
foods.sort(key=lambda r: (r[1], r[0].lower().translate(str.maketrans({"æ": "{", "ø": "|", "å": "}"}))))
out = pathlib.Path(__file__).parent.parent / "assets/mat.json"
out.write_text(json.dumps({"groups": [g["name"] for g in top], "foods": foods},
                          ensure_ascii=False, separators=(",", ":")))
print(len(foods), out.stat().st_size)
