import hashlib, sys, os
fc = open(sys.argv[1], encoding='utf-8').read()
out = sys.argv[2]
def one(s, a, b):
    i = s.index(a); assert s.count(a) == 1, a
    j = s.index(b, i) ; return s[i:j]
opens = "open ArithmeticFunction\nopen Filter Real\nopen scoped omega Omega\n"
assert fc.count(opens) == 1
fblock = one(fc, "/-- `f r N` is the maximum", "\n\n/--\nLet $r") + "\n"
t535 = one(fc, "theorem erdos_535 : ", " := by\n  sorry")[len("theorem erdos_535 : "):]
tfirst = one(fc, "theorem erdos_535.variants.first_open_case : ", " := by\n  sorry")[len("theorem erdos_535.variants.first_open_case : "):]
frags = {"opens": opens, "f": fblock, "t535": t535, "tfirst": tfirst}
for k, v in frags.items():
    print(f"{k}\t{len(v.encode())}\t{hashlib.sha256(v.encode()).hexdigest()}")
    open(os.path.join(out, "..", "frag-" + k + ".txt"), "w", encoding="utf-8").write(v)
hdr_note = "formal-conjectures 9097e2f90e66d2f6244209cb1c07f7120d17ec53, FormalConjectures/ErdosProblems/535.lean (sha256 cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591)"
lts = f"""import Mathlib

/-!
Erdős 535: formulering, alleen Mathlib. De `open`-regels, het blok met `f` en de typen van
`erdos_535` en `erdos_535.variants.first_open_case` zijn letterlijk overgenomen uit
{hdr_note}.
Hier staan ze als `def Statement : Prop` en `def StatementFirst : Prop`, zonder `sorry`.
-/

{opens}
namespace Erdos535

{fblock}
/-- Type van `Erdos535.erdos_535`. -/
def Statement : Prop := {t535}

/-- Type van `Erdos535.erdos_535.variants.first_open_case`. -/
def StatementFirst : Prop := {tfirst}

end Erdos535
"""
shim = f"""import Lts535

/-!
Vervangmodule voor `FormalConjectures.ErdosProblems.«535»`, zodat de reductie
`reductions/Erdos535.erdos_535.R2.lean` ongewijzigd compileert zonder formal-conjectures.
`f` komt uit `Lts535`; de twee stellingen hebben letterlijk het type uit
{hdr_note},
en zijn net als daar met `sorry` gelaten. De reductie gebruikt alleen hun type (`type_of%`).
-/

{opens}
namespace Erdos535

theorem erdos_535 : {t535} := by
  sorry

theorem erdos_535.variants.first_open_case : {tfirst} := by
  sorry

end Erdos535
"""
open(os.path.join(out, "Lts535.lean"), "w", encoding="utf-8").write(lts)
os.makedirs(os.path.join(out, "FormalConjectures/ErdosProblems"), exist_ok=True)
open(os.path.join(out, "FormalConjectures/ErdosProblems/535.lean"), "w", encoding="utf-8").write(shim)
for name, s in [("Lts535", lts), ("shim", shim)]:
    for k, v in frags.items():
        if not (name == "shim" and k == "f"): assert s.count(v) == 1, (name, k)
print("alle fragmenten precies 1x in Lts535 en shim")
