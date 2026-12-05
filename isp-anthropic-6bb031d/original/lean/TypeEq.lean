/-
TypeEq (eigen, spoor B, 2026-12-05). Zonder initializers (`withImportModules`), alleen de constantentabel.
Gebruik: lean --run TypeEq.lean <Module> --names N... [--imports M...] [--present M...]
Drukt per naam: "TYPE <naam> <soort> levelParams=<..> :: <type, Expr.dbgToString>" en per M na --imports:
"IMPORTS <M> := [..]" (de directe imports van die module volgens de header), en per M na --present:
"AANWEZIG <M> ja|nee" (zit module M in de importsluiting?). Exit 0 als alles gevonden is;
het oordeel (vergelijken met verwachte regels, en tussen twee modules) ligt bij het script.
-/
import Lean
open Lean

def splitAt (marker : String) (args : List String) : List String × List String :=
  match args.idxOf? marker with
  | some i => (args.take i, args.drop (i + 1))
  | none => (args, [])

def kind : ConstantInfo → String
  | .axiomInfo _ => "axiom" | .defnInfo _ => "def" | .thmInfo _ => "thm" | .opaqueInfo _ => "opaque"
  | .quotInfo _ => "quot" | .inductInfo _ => "inductive" | .ctorInfo _ => "ctor" | .recInfo _ => "rec"

unsafe def main (args : List String) : IO UInt32 := do
  let (args, pres) := splitAt "--present" args
  let (args, imps) := splitAt "--imports" args
  let (args, names) := splitAt "--names" args
  let [m] := args | IO.eprintln "gebruik: <Module> --names N... [--imports M...] [--present M...]"; return 2
  initSearchPath (← findSysroot)
  Lean.withImportModules #[{module := m.toName}] {} fun env => do
    IO.println s!"modules geïmporteerd: {env.header.moduleNames.size}"
    let mut rc : UInt32 := 0
    for n in names do
      match env.constants.find? n.toName with
      | some ci => IO.println s!"TYPE {n} {kind ci} levelParams={ci.levelParams} :: {ci.type.dbgToString}"
      | none => IO.println s!"TYPE {n} ONTBREEKT"; rc := 3
    for im in imps do
      match env.header.moduleNames.idxOf? im.toName with
      | some i =>
        let is := env.header.moduleData[i]!.imports.map (·.module)
        IO.println s!"IMPORTS {im} := {is.toList}"
      | none => IO.println s!"IMPORTS {im} ONTBREEKT"; rc := 3
    for p in pres do
      IO.println s!"AANWEZIG {p} {if env.header.moduleNames.contains p.toName then "ja" else "nee"}"
    return rc
