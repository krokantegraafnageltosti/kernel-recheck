#!/usr/bin/env python3
"""zcount.py EXPORT CLOSURE.tsv (eigen, Z0 2026-12-03): telt de declaraties in een lean4export-bestand
(zoals nanoda: axiom+def+thm+opaque+quot+types+ctors+recs) per groep van modules, met de module uit de
ZClosure-tsv. Groepen als KernelAudit run 3 (eerste passende wint). Meldt ook declaraties zonder module
en constanten uit de afsluiting die niet in de export staan. Alleen standaardbibliotheek; python3 -I."""
import json, sys
GROUPS = [("BorderVNP", "OAI.Computability.BorderVNP"), ("VPVNP", "OAI.Computability.VPVNP"),
          ("Combinatorics", "OAI.Combinatorics"), ("OAI-overig", "OAI"), ("Lemmata", "Lemmata"),
          ("FixedPointTheorems", "FixedPointTheorems")]
KEYS = ("axiom", "def", "thm", "opaque", "quot", "inductive")

def group(mod):
    for lbl, p in GROUPS:
        if mod == p or mod.startswith(p + "."):
            return lbl
    return "vertrouwd/eigen (Lean, Mathlib, pakketten, eigen modules)"

def main(exp, tsv):
    mod = {}
    for line in open(tsv, encoding="utf-8"):
        n, m, k = line.rstrip("\n").split("\t")
        mod[n] = m
    names = {0: ()}
    decls = []
    with open(exp, encoding="utf-8") as f:
        next(f)
        for line in f:
            if not line.startswith('{"'):
                continue
            key = line[2:line.find('"', 2)]
            if key == "in":
                o = json.loads(line)
                if "str" in o:
                    names[o["in"]] = names[o["str"]["pre"]] + (o["str"]["str"],)
                else:
                    names[o["in"]] = names[o["num"]["pre"]] + ("#%d" % int(o["num"]["i"]),)
            elif key in KEYS:
                o = json.loads(line)[key]
                if key == "inductive":
                    for part in ("types", "ctors", "recs"):
                        decls += [d["name"] for d in o[part]]
                else:
                    decls.append(o["name"])
    cnt, mods, nomod = {}, {}, []
    seen = set()
    for i in decls:
        n = "\x1f".join(str(c) for c in names[i])
        seen.add(n)
        m = mod.get(n)
        if m is None:
            nomod.append(n.replace("\x1f", "."))
            m = "(niet in afsluiting)"
        g = group(m)
        cnt[g] = cnt.get(g, 0) + 1
        mods.setdefault(g, set()).add(m)
    print(f"declaraties in de export: {len(decls)}")
    for lbl in [g for g, _ in GROUPS] + sorted(set(cnt) - {g for g, _ in GROUPS}):
        if lbl in cnt:
            print(f"  {lbl}: {cnt[lbl]} declaraties uit {len(mods[lbl])} modules")
    print(f"export-declaraties zonder module in de afsluiting: {len(nomod)} {nomod[:10]}")
    extra = [n.replace("\x1f", ".") for n in mod if n not in seen]
    print(f"constanten in de afsluiting die niet in de export staan: {len(extra)} {sorted(extra)[:10]}")
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
