/-
ModCount: telt de importsluiting van de opgegeven modules, zonder initializers
(`withImportModules`, zoals KernelAudit). Uitvoer: totaal en per eerste naamcomponent.
Gebruik: lean --run ModCount.lean <Module>...
-/
import Lean
open Lean

unsafe def main (args : List String) : IO UInt32 := do
  if args.isEmpty then IO.eprintln "gebruik: <Module>..."; return 2
  initSearchPath (← findSysroot)
  let imps := args.toArray.map fun a => ({module := a.toName} : Import)
  Lean.withImportModules imps {} fun env => do
    let ms := env.header.moduleNames
    IO.println s!"MODULES in de importsluiting van {args}: {ms.size}"
    let mut cnt : Std.HashMap String Nat := {}
    for m in ms do
      let r := match m.components.head? with | some c => c.toString | none => "(leeg)"
      cnt := cnt.insert r (cnt.getD r 0 + 1)
    let rows := cnt.toArray.qsort fun a b => a.2 > b.2 || (a.2 == b.2 && a.1 < b.1)
    for (r, n) in rows do IO.println s!"  {n}\t{r}"
    IO.println s!"constanten in de omgeving: {env.constants.fold (fun n _ _ => n + 1) 0}"
  return 0
