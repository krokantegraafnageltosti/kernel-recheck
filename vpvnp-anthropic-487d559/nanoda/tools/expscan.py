#!/usr/bin/env python3
"""expscan.py: eigen, onafhankelijke lezing van een lean4export-bestand (formaat 3.1.x).

Draait in de CHECKER met `python3 -I`. Alleen de standaardbibliotheek.

Wat het doet:
  1. namen opbouwen per component (Name.str / Name.num), zoals Lean ze heeft;
  2. declaraties tellen per soort, en het aantal dat nanoda moet melden ("Checked N declarations"):
     axiom + def + thm + opaque + quot + per inductive-record (types + ctors + recs);
  3. axioma's per naamcomponent vergelijken met [propext], [Classical, choice], [Quot, sound]
     (dus niet via een samengevoegde string; vangt nanoda-issue #94 af);
  4. declaratienamen met een punt *binnen* een component melden (de constructie van #94);
  5. --require NAAM: deze declaraties moeten in het bestand staan;
  6. --link STELLING=TYPE=WAARDE: de thm STELLING moet als type de constante TYPE hebben en als
     waarde de constante WAARDE (zo staat vast dat de stelling aan haar formulering vastzit);
  7. --namespace NS=K: precies K declaraties waarvan de eerste component NS is.

Exitcodes: 0 alles in orde | 3 niet-toegestaan axioma | 4 onleesbaar/ongeldig | 5 vereiste naam
ontbreekt | 6 link klopt niet | 7 aantal in namespace klopt niet
"""
import json
import sys

ALLOWED = {("propext",), ("Classical", "choice"), ("Quot", "sound")}
DECL_KEYS = ("axiom", "def", "thm", "opaque", "quot", "inductive")


def comps_of(dotted):
    return tuple(dotted.split("."))


def show(c):
    return ".".join(str(x) for x in c) if all("." not in str(x) for x in c) else repr(c)


def main(argv):
    if len(argv) < 2:
        print("gebruik: expscan.py EXPORT [--require N]... [--link T=TYPE=VAL]... [--namespace NS=K]...")
        return 4
    path = argv[1]
    requires, links, namespaces = [], [], []
    i = 2
    while i < len(argv):
        a = argv[i]
        if a in ("--require", "--link", "--namespace") and i + 1 < len(argv):
            v = argv[i + 1]
            if a == "--require":
                requires.append(v)
            elif a == "--link":
                parts = v.split("=")
                if len(parts) != 3:
                    print(f"ongeldige --link {v}")
                    return 4
                links.append(parts)
            else:
                ns, k = v.split("=")
                namespaces.append((ns, int(k)))
            i += 2
        else:
            print(f"onbekend argument {a}")
            return 4

    names = {0: ()}
    const_expr = {}          # ie -> name-index, alleen voor const-expressies
    decls = {}               # naam-tuple -> soort
    thm_tv = {}              # naam-tuple -> (type-ie, waarde-ie)
    counts = {k: 0 for k in DECL_KEYS}
    ind_parts = {"types": 0, "ctors": 0, "recs": 0}
    first_keys = {}
    meta = None
    dup = []
    lines = 0

    def add_decl(nidx, kind):
        n = names[nidx]
        if n in decls:
            dup.append(n)
        decls[n] = kind
        return n

    try:
        with open(path, "r", encoding="utf-8") as f:
            for line in f:
                lines += 1
                if lines == 1:
                    meta = json.loads(line).get("meta")
                    continue
                if not line.startswith('{"'):
                    if line.strip():
                        raise ValueError(f"regel {lines}: geen JSON-object")
                    continue
                q = line.find('"', 2)
                key = line[2:q]
                first_keys[key] = first_keys.get(key, 0) + 1
                if key == "in":
                    o = json.loads(line)
                    if "str" in o:
                        names[o["in"]] = names[o["str"]["pre"]] + (o["str"]["str"],)
                    elif "num" in o:
                        names[o["in"]] = names[o["num"]["pre"]] + (int(o["num"]["i"]),)
                    else:
                        raise ValueError(f"regel {lines}: onbekende naamvorm")
                elif key == "const":
                    o = json.loads(line)
                    const_expr[o["ie"]] = o["const"]["name"]
                elif key in DECL_KEYS:
                    o = json.loads(line)[key]
                    counts[key] += 1
                    if key == "inductive":
                        for part in ("types", "ctors", "recs"):
                            for d in o[part]:
                                ind_parts[part] += 1
                                add_decl(d["name"], {"types": "inductive", "ctors": "ctor", "recs": "rec"}[part])
                    else:
                        n = add_decl(o["name"], key)
                        if key == "thm":
                            thm_tv[n] = (o["type"], o["value"])
    except (ValueError, KeyError, json.JSONDecodeError) as e:
        print(f"ONLEESBAAR: {e}")
        return 4

    print(f"bestand: {path}")
    print(f"regels: {lines}; namen: {len(names) - 1}; const-expressies: {len(const_expr)}")
    print(f"meta: {json.dumps(meta, sort_keys=True)}")
    print("eerste sleutels per regel: " + ", ".join(f"{k}={v}" for k, v in sorted(first_keys.items())))
    print("records: " + ", ".join(f"{k}={counts[k]}" for k in DECL_KEYS))
    print("inductive-records bevatten: " + ", ".join(f"{k}={v}" for k, v in ind_parts.items()))
    expected = (counts["axiom"] + counts["def"] + counts["thm"] + counts["opaque"] + counts["quot"]
                + ind_parts["types"] + ind_parts["ctors"] + ind_parts["recs"])
    print(f"NANODA_VERWACHT {expected}")
    print(f"unieke declaratienamen: {len(decls)}; dubbel: {len(dup)} {[show(d) for d in dup[:10]]}")
    rc = 0
    if dup:
        rc = 4

    # axioma's per component
    axioms = sorted((n for n, k in decls.items() if k == "axiom"), key=repr)
    bad_ax = [n for n in axioms if n not in ALLOWED]
    for n in axioms:
        print(f"axioma {n!r}: {'toegestaan' if n in ALLOWED else 'NIET TOEGESTAAN'}")
    # #94: punt binnen een component
    dotted = [n for n in decls if any(isinstance(c, str) and "." in c for c in n)]
    dotted_ax = [n for n in dotted if decls[n] == "axiom"]
    print(f"declaraties met een punt binnen een naamcomponent (#94-constructie): {len(dotted)}, "
          f"waarvan axioma's: {len(dotted_ax)}")
    for n in sorted(dotted, key=repr)[:20]:
        print(f"  {decls[n]} {n!r}")

    # vereiste namen
    missing = []
    for r in requires:
        k = decls.get(comps_of(r))
        print(f"vereist {r}: {k if k else 'ONTBREEKT'}")
        if not k:
            missing.append(r)

    # links
    bad_links = []
    for t, ty, val in links:
        tv = thm_tv.get(comps_of(t))
        if tv is None:
            print(f"link {t}: GEEN thm met deze naam")
            bad_links.append(t)
            continue
        got_ty = names.get(const_expr.get(tv[0], -1))
        got_val = names.get(const_expr.get(tv[1], -1))
        ok = got_ty == comps_of(ty) and got_val == comps_of(val)
        print(f"link {t} : {show(got_ty) if got_ty else '(geen constante)'} := "
              f"{show(got_val) if got_val else '(geen constante)'}  -> {'ok' if ok else 'KLOPT NIET'}"
              f" (verwacht {ty} := {val})")
        if not ok:
            bad_links.append(t)

    bad_ns = []
    for ns, k in namespaces:
        got = sorted(show(n) for n in decls if n and n[0] == ns)
        print(f"namespace {ns}: {len(got)} declaraties (verwacht {k}): {got}")
        if len(got) != k:
            bad_ns.append(ns)

    if bad_ax:
        print(f"UITSLAG: niet-toegestane axioma's {[repr(n) for n in bad_ax]}")
        return 3
    if rc:
        print("UITSLAG: dubbele declaratienamen")
        return rc
    if missing:
        print(f"UITSLAG: vereiste declaraties ontbreken: {missing}")
        return 5
    if bad_links:
        print(f"UITSLAG: links kloppen niet: {bad_links}")
        return 6
    if bad_ns:
        print(f"UITSLAG: aantal in namespace klopt niet: {bad_ns}")
        return 7
    print("UITSLAG: in orde")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
