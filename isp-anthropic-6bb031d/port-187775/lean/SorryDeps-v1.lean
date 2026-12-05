/-
SorryDeps (eigen, spoor A, 2026-12-04): welke constanten in de importsluiting van een module hangen
(transitief) af van een gegeven axioma? Zonder initializers (`withImportModules`, loadExts standaard
false, zoals KernelAudit), alleen via de constantentabel. Randen zoals `closure` in KernelAudit:
type en waarde, inductive -> ctors, ctor -> inductive, rec -> regels.

Gebruik: lean --run SorryDeps.lean <Module> --axioms A... --roots R...
Uitvoer per axioma A: "AFHANKELIJK <A> <aantal>" en per constante een regel
"  DEP <A> <naam> <module> <soort> <direct|indirect>"; per wortel R:
"WORTEL <R> afsluiting <n>; daarin afhankelijk van <A>: [..]".
Exit 0 als alles berekend is; het oordeel ligt bij het script.
-/
import Lean
open Lean

def deps (ci : ConstantInfo) : Array Name := Id.run do
  let mut es : Array Expr := #[ci.type]
  let mut out : Array Name := #[]
  match ci with
  | .defnInfo v   => es := es.push v.value
  | .thmInfo v    => es := es.push v.value
  | .opaqueInfo v => es := es.push v.value
  | .inductInfo v => out := out ++ v.ctors.toArray
  | .ctorInfo v   => out := out.push v.induct
  | .recInfo v    => for r in v.rules do es := es.push r.rhs
  | _ => pure ()
  for e in es do out := out ++ e.getUsedConstants
  return out

def kind : ConstantInfo → String
  | .axiomInfo _ => "axiom" | .defnInfo _ => "def" | .thmInfo _ => "thm" | .opaqueInfo _ => "opaque"
  | .quotInfo _ => "quot" | .inductInfo _ => "inductive" | .ctorInfo _ => "ctor" | .recInfo _ => "rec"

def moduleOf (env : Environment) (c : Name) : Name :=
  match env.getModuleIdxFor? c with
  | some i => env.header.moduleNames[i.toNat]!
  | none => `«(geen module)»

partial def closure (env : Environment) (root : Name) : NameSet := Id.run do
  let mut seen : NameSet := {}
  let mut todo : Array Name := #[root]
  while h : todo.size > 0 do
    let c := todo.back
    todo := todo.pop
    if seen.contains c then continue
    seen := seen.insert c
    if let some ci := env.constants.find? c then todo := todo ++ deps ci
  return seen

def splitAt (marker : String) (args : List String) : List String × List String :=
  match args.idxOf? marker with
  | some i => (args.take i, args.drop (i + 1))
  | none => (args, [])

unsafe def main (args : List String) : IO UInt32 := do
  let (args, roots) := splitAt "--roots" args
  let (args, axs) := splitAt "--axioms" args
  let [m] := args | IO.eprintln "gebruik: <Module> --axioms A... --roots R..."; return 2
  initSearchPath (← findSysroot)
  Lean.withImportModules #[{module := m.toName}] {} fun env => do
    IO.println s!"modules geïmporteerd: {env.header.moduleNames.size}"
    -- omgekeerde graaf: gebruikte constante -> gebruikers, met indices (Array.modify werkt ter plaatse)
    let (names, idx) := env.constants.fold (init := ((#[] : Array Name), ({} : Std.HashMap Name Nat)))
      fun (ns, ix) c _ => (ns.push c, ix.insert c ns.size)
    let n := names.size
    let mut revI : Array (Array Nat) := Array.replicate n #[]
    for h : i in [0:n] do
      if let some ci := env.constants.find? names[i] then
        for d in deps ci do
          if let some j := idx[d]? then revI := revI.modify j (·.push i)
    let rev (c : Name) : Array Name := match idx[c]? with
      | some j => revI[j]!.map (names[·]!)
      | none => #[]
    IO.println s!"constanten in de omgeving: {n}"
    let rootClos := roots.map fun r => (r, closure env r.toName)
    for (r, cl) in rootClos do
      unless env.constants.contains r.toName do IO.println s!"WORTEL {r} ONTBREEKT"; return 3
      IO.println s!"WORTEL {r}: afsluiting {cl.size} constanten"
    for a in axs do
      let a := a.toName
      let some aci := env.constants.find? a | IO.println s!"AXIOMA {a} ONTBREEKT"; return 3
      unless aci matches .axiomInfo _ do IO.println s!"{a} IS GEEN AXIOMA"; return 3
      let direct : NameSet := (rev a).foldl (·.insert ·) {}
      let mut seen : NameSet := {}
      let mut todo : Array Name := rev a
      while h : todo.size > 0 do
        let c := todo.back
        todo := todo.pop
        if seen.contains c || c == a then continue
        seen := seen.insert c
        todo := todo ++ rev c
      let rows := seen.toArray.qsort Name.lt
      IO.println s!"AFHANKELIJK {a} {rows.size}"
      for c in rows do
        let k := match env.constants.find? c with | some ci => kind ci | none => "?"
        IO.println s!"  DEP {a} {c} {moduleOf env c} {k} {if direct.contains c then "direct" else "indirect"}"
      for (r, cl) in rootClos do
        let hit := rows.filter cl.contains
        IO.println s!"WORTEL {r}: afhankelijk van {a} in de afsluiting: {hit.toList}"
    return 0
