"""trustcheck.py EXPORT: het axioma Lean.trustCompiler moet type `True` (const, geen universes) hebben,
zonder universe-parameters. Exit 0 ok, 1 niet. Alleen standaardbibliotheek; draai met python3 -I."""
import json, sys
names = {0: ()}
consts = {}
ax = None
with open(sys.argv[1], encoding="utf-8") as f:
    for line in f:
        if line.startswith('{"in":'):
            o = json.loads(line)
            if "str" in o:
                names[o["in"]] = names[o["str"]["pre"]] + (o["str"]["str"],)
            else:
                names[o["in"]] = names[o["num"]["pre"]] + (int(o["num"]["i"]),)
        elif line.startswith('{"const":'):
            o = json.loads(line)
            if "const" in o:
                consts[o["ie"]] = (o["const"]["name"], o["const"]["us"])
        elif line.startswith('{"axiom":'):
            o = json.loads(line)["axiom"]
            if names.get(o["name"]) == ("Lean", "trustCompiler"):
                ax = o
if ax is None:
    print("trustcheck: Lean.trustCompiler niet gevonden"); sys.exit(1)
c = consts.get(ax["type"])
ty = (names.get(c[0]), c[1]) if c else None
print(f"trustcheck: Lean.trustCompiler levelParams={ax['levelParams']} isUnsafe={ax['isUnsafe']} type={ty}")
ok = c is not None and names.get(c[0]) == ("True",) and c[1] == [] and ax["levelParams"] == [] and not ax["isUnsafe"]
print("trustcheck: " + ("type is True, in orde" if ok else "AFWIJKING"))
sys.exit(0 if ok else 1)
