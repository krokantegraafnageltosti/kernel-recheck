/-
ZClosure (eigen, Z0 zonnebloem 2026-12-03): afsluiting van een paar stellingen, met module per constante,
en voor elk axioma buiten de drie het pad vanaf de wortel. Zonder initializers (withImportModules, zoals
KernelAudit). Gebruik: lean --run ZClosure.lean <Module> <uit.tsv> <wortel>...
Uitvoer-tsv: naamcomponenten gescheiden door \x1f (getal-component als #n) TAB module TAB soort.
Exit 0: alleen propext/Classical.choice/Quot.sound | 3: ander axioma (pad afgedrukt) | 4: ontbrekend.
-/
import Lean
open Lean

def allowed : List Name := [``propext, ``Classical.choice, ``Quot.sound]

def kindOf : ConstantInfo → String
  | .axiomInfo _ => "axiom" | .defnInfo _ => "def" | .thmInfo _ => "thm" | .opaqueInfo _ => "opaque"
  | .quotInfo _ => "quot" | .inductInfo _ => "inductive" | .ctorInfo _ => "ctor" | .recInfo _ => "rec"

def enc : Name → List String
  | .anonymous => []
  | .str p s => enc p ++ [s]
  | .num p n => enc p ++ [s!"#{n}"]

def moduleOf (env : Environment) (c : Name) : Name :=
  match env.getModuleIdxFor? c with
  | some i => env.header.moduleNames[i.toNat]!
  | none => `«(geen module)»

unsafe def main (args : List String) : IO UInt32 := do
  let modName :: outPath :: roots := args | IO.eprintln "gebruik: <Module> <uit.tsv> <wortel>..."; return 2
  initSearchPath (← findSysroot)
  Lean.withImportModules #[{module := modName.toName}] {} fun env => do
    IO.println s!"modules geïmporteerd: {env.header.moduleNames.size}"
    let mut parent : NameMap Name := {}
    let mut seen : NameSet := {}
    let mut missing : Array Name := #[]
    let mut todo : Array Name := #[]
    for r in roots do
      todo := todo.push r.toName
    let mut i := 0
    while h : i < todo.size do
      let c := todo[i]
      i := i + 1
      if seen.contains c then continue
      seen := seen.insert c
      let some ci := env.constants.find? c | missing := missing.push c; continue
      let mut es : Array Expr := #[ci.type]
      let mut next : Array Name := #[]
      match ci with
      | .defnInfo v   => es := es.push v.value
      | .thmInfo v    => es := es.push v.value
      | .opaqueInfo v => es := es.push v.value
      | .inductInfo v => next := next ++ v.ctors.toArray
      | .ctorInfo v   => next := next.push v.induct
      | .recInfo v    => for r in v.rules do es := es.push r.rhs
      | _ => pure ()
      for e in es do
        next := next ++ e.getUsedConstants
      for d in next do
        unless seen.contains d || parent.contains d do
          parent := parent.insert d c
        todo := todo.push d
    let h ← IO.FS.Handle.mk outPath .write
    let mut axs : Array Name := #[]
    for c in seen do
      match env.constants.find? c with
      | some ci =>
        h.putStrLn s!"{"\x1f".intercalate (enc c)}\t{moduleOf env c}\t{kindOf ci}"
        if let .axiomInfo _ := ci then axs := axs.push c
      | none => pure ()
    h.flush
    IO.println s!"afsluiting: {seen.size} constanten; ontbrekend: {missing.toList}"
    IO.println s!"AXIOMA'S: {axs.qsort Name.lt}"
    let bad := axs.filter (!allowed.contains ·)
    for a in bad do
      let mut path : List Name := [a]
      let mut cur := a
      let mut n := 0
      while n < 100000 do
        n := n + 1
        match parent.find? cur with
        | some p => path := p :: path; cur := p
        | none => break
      IO.println s!"PAD naar {a}:"
      for p in path do
        IO.println s!"  {p}  [{moduleOf env p}]"
    unless missing.isEmpty do return 4
    unless bad.isEmpty do return 3
    return 0
