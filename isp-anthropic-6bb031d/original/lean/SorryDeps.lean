/-
SorryDeps versie 2 (eigen, spoor A, 2026-12-04/05; v2: namen/index zonder kwadratische kopie, flush per regel): welke constanten in de importsluiting van een module hangen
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

def say (s : String) : IO Unit := do
  let o ← IO.getStdout
  o.putStrLn s
  o.flush

def progress (s : String) : IO Unit := do
  say s!"VOORTGANG {(← IO.monoMsNow)} ms: {s}"

unsafe def main (args : List String) : IO UInt32 := do
  let (args, roots) := splitAt "--roots" args
  let (args, axs) := splitAt "--axioms" args
  let [m] := args | IO.eprintln "gebruik: <Module> --axioms A... --roots R..."; return 2
  initSearchPath (← findSysroot)
  Lean.withImportModules #[{module := m.toName}] {} fun env => do
    say s!"modules geïmporteerd: {env.header.moduleNames.size}"
    -- omgekeerde graaf: gebruikte constante -> gebruikers, met indices (Array.modify werkt ter plaatse)
    progress "import klaar"
    -- versie 2: eerst de namen (geen gedeelde verwijzing naar de array tijdens push), dan de index
    let names : Array Name := env.constants.fold (init := #[]) fun ns c _ => ns.push c
    let n := names.size
    let mut idx : Std.HashMap Name Nat := Std.HashMap.emptyWithCapacity n
    for h : i in [0:n] do
      idx := idx.insert names[i] i
    progress s!"namen en index klaar: {n}"
    let mut revI : Array (Array Nat) := Array.replicate n #[]
    for h : i in [0:n] do
      if let some ci := env.constants.find? names[i] then
        for d in deps ci do
          if let some j := idx[d]? then revI := revI.modify j (·.push i)
    progress "omgekeerde graaf klaar"
    let rev (c : Name) : Array Name := match idx[c]? with
      | some j => revI[j]!.map (names[·]!)
      | none => #[]
    say s!"constanten in de omgeving: {n}"
    progress "afsluitingen van de wortels"
    let rootClos := roots.map fun r => (r, closure env r.toName)
    for (r, cl) in rootClos do
      unless env.constants.contains r.toName do say s!"WORTEL {r} ONTBREEKT"; return 3
      say s!"WORTEL {r}: afsluiting {cl.size} constanten"
    for a in axs do
      progress s!"axioma {a}"
      let a := a.toName
      let some aci := env.constants.find? a | say s!"AXIOMA {a} ONTBREEKT"; return 3
      unless aci matches .axiomInfo _ do say s!"{a} IS GEEN AXIOMA"; return 3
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
      say s!"AFHANKELIJK {a} {rows.size}"
      for c in rows do
        let k := match env.constants.find? c with | some ci => kind ci | none => "?"
        say s!"  DEP {a} {c} {moduleOf env c} {k} {if direct.contains c then "direct" else "indirect"}"
      for (r, cl) in rootClos do
        let hit := rows.filter cl.contains
        say s!"WORTEL {r}: afhankelijk van {a} in de afsluiting: {hit.toList}"
    progress "klaar"
    return 0
