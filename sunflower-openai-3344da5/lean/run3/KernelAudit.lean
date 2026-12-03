/-
KernelAudit: onafhankelijke controle van één stelling, zonder initializers
van geïmporteerde modules uit te voeren (`loadExts := false`).

Gebruik: lean --run KernelAudit.lean <ChallengeModule> <SolutionModule>
           <StatementDef> <TheoremName> <niet-vertrouwd-prefix>...

1. Importeert ChallengeModule (vertrouwd) en SolutionModule (niet vertrouwd).
2. Laat de kernel `KernelAudit.check : StatementDef.{u} := TheoremName.{u}`
   toevoegen: de stelling heeft dus het type van de vertrouwde formulering.
3. Loopt zelf de afhankelijkheden van TheoremName af via de constanten-tabel
   en somt de axioma's op. De voorberekende axiomalijsten in de .olean-bestanden
   (`#print axioms` gebruikt die) worden niet gebruikt.
4. Controleert dat geen constante in de formulering uit een niet-vertrouwd
   prefix komt.
Exitcode 0 alleen als alles klopt en de axioma's binnen de toegestane drie vallen.

Uitbreiding (run 3), alleen extra uitvoer; de controles 1-4 zijn ongewijzigd:
  ... <prefix>... [--groups label=prefix[,prefix]...] [--has naam...]
5. Telt de afsluiting van TheoremName per groep van module-voorvoegsels
   (eerste passende groep wint, dus zet de ruimste groep achteraan), en per
   module-voorvoegsel van drie delen binnen de niet-vertrouwde voorvoegsels.
6. Meldt voor elke naam na --has of die in de afsluiting zit, en uit welke module.
-/
import Lean
open Lean

def allowed : List Name := [``propext, ``Classical.choice, ``Quot.sound]

/-- Alle constanten die `c` (transitief) gebruikt, via de constanten-tabel. -/
partial def closure (env : Environment) (root : Name) : IO (NameSet × NameSet) := do
  let mut seen : NameSet := {}
  let mut missing : NameSet := {}
  let mut todo : Array Name := #[root]
  while h : todo.size > 0 do
    let c := todo.back
    todo := todo.pop
    if seen.contains c then continue
    seen := seen.insert c
    let some ci := env.constants.find? c | missing := missing.insert c; continue
    let mut es : Array Expr := #[ci.type]
    match ci with
    | .defnInfo v   => es := es.push v.value
    | .thmInfo v    => es := es.push v.value
    | .opaqueInfo v => es := es.push v.value
    | .inductInfo v => todo := todo ++ v.ctors.toArray
    | .ctorInfo v   => todo := todo.push v.induct
    | .recInfo v    => for r in v.rules do es := es.push r.rhs
    | _ => pure ()
    for e in es do
      todo := todo ++ e.getUsedConstants
  return (seen, missing)

def moduleOf (env : Environment) (c : Name) : Name :=
  match env.getModuleIdxFor? c with
  | some i => env.header.moduleNames[i.toNat]!
  | none => `«(geen module)»

/-- Splitst `args` bij de eerste `marker`: (ervoor, erna). -/
def splitAt (marker : String) (args : List String) : List String × List String :=
  match args.idxOf? marker with
  | some i => (args.take i, args.drop (i + 1))
  | none => (args, [])

/-- Eerste drie delen van een modulenaam. -/
def prefix3 (m : Name) : Name :=
  m.components.take 3 |>.foldl (fun acc c => acc ++ c) Name.anonymous

unsafe def main (args : List String) : IO UInt32 := do
  let (args, hasArgs) := splitAt "--has" args
  let (args, groupArgs) := splitAt "--groups" args
  let challenge :: solution :: stmt :: thm :: untrusted := args
    | IO.eprintln "gebruik: <Challenge> <Solution> <StatementDef> <Theorem> <prefix>... [--groups label=p,q ...] [--has naam ...]"; return 2
  let groups ← groupArgs.mapM fun g => match g.splitOn "=" with
    | [l, ps] => pure (l, (ps.splitOn ",").map String.toName)
    | _ => throw <| .userError s!"groep '{g}' heeft niet de vorm label=prefix[,prefix]"
  let (challenge, solution, stmt, thm) :=
    (challenge.toName, solution.toName, stmt.toName, thm.toName)
  let untrusted := untrusted.map String.toName
  initSearchPath (← findSysroot)
  Lean.withImportModules #[{module := challenge}, {module := solution}] {} fun env => do
    IO.println s!"modules geïmporteerd: {env.header.moduleNames.size}"
    -- 2. formulering
    let some sci := env.constants.find? stmt | throw <| .userError s!"{stmt} niet gevonden"
    let some tci := env.constants.find? thm | throw <| .userError s!"{thm} niet gevonden"
    IO.println s!"formulering {stmt} uit module {moduleOf env stmt}, universes {sci.levelParams}"
    IO.println s!"stelling {thm} uit module {moduleOf env thm}, universes {tci.levelParams}"
    let us := sci.levelParams
    if us.length != tci.levelParams.length then
      throw <| .userError "aantal universe-parameters verschilt"
    let lvls := us.map Level.param
    let decl := Declaration.thmDecl {
      name := `KernelAudit.check, levelParams := us
      type := mkConst stmt lvls, value := mkConst thm lvls }
    match env.toKernelEnv.addDeclCore 0 0 decl (cancelTk? := none) with
    | .ok _ => IO.println s!"KERNEL: {thm} heeft het type {stmt} (geaccepteerd)"
    | .error e =>
      IO.println s!"KERNEL WEIGERT: {(← (e.toMessageData {}).toString)}"
      throw <| .userError "formulering komt niet overeen"
    -- 4. formulering alleen uit vertrouwde modules
    let (sClos, sMiss) ← closure env stmt
    let mut bad := #[]
    for c in sClos do
      let m := moduleOf env c
      if untrusted.any (·.isPrefixOf m) then bad := bad.push (c, m)
    IO.println s!"formulering gebruikt {sClos.size} constanten; ontbrekend: {sMiss.toList}; uit niet-vertrouwde modules: {bad.toList}"
    unless bad.isEmpty && sMiss.isEmpty do throw <| .userError "formulering niet zuiver"
    -- 3. eigen axiomaberekening
    let (clos, miss) ← closure env thm
    let axs := clos.toList.filter fun c => match env.constants.find? c with
      | some (.axiomInfo _) => true | _ => false
    let fromSol := clos.toList.filter fun c => untrusted.any (·.isPrefixOf (moduleOf env c))
    IO.println s!"stelling gebruikt {clos.size} constanten, waarvan {fromSol.length} uit niet-vertrouwde modules"
    IO.println s!"ontbrekende constanten: {miss.toList}"
    IO.println s!"AXIOMA'S (eigen berekening): {axs.toArray.qsort Name.lt}"
    -- ter vergelijking: wat de .olean-bestanden zelf zeggen
    let (viaExt, _) ← (Lean.collectAxioms thm : CoreM (Array Name)).toIO
      {fileName := "<kernelaudit>", fileMap := default} {env := env}
    IO.println s!"axioma's volgens .olean-gegevens (#print axioms): {viaExt}"
    let unsafeOrPartial := clos.toList.filter fun c => match env.constants.find? c with
      | some ci => ci.isUnsafe || ci.isPartial | none => false
    IO.println s!"unsafe/partial in afhankelijkheden: {unsafeOrPartial}"
    unless miss.isEmpty && unsafeOrPartial.isEmpty && axs.all allowed.contains do
      throw <| .userError "axioma's of afhankelijkheden niet in orde"
    unless (viaExt.toList.mergeSort (·.lt ·)) == (axs.mergeSort (·.lt ·)) do
      IO.println "LET OP: .olean-axiomagegevens wijken af van eigen berekening"
    -- 5. uitsplitsing van de afsluiting (alleen uitvoer, geen oordeel)
    unless groups.isEmpty do
      IO.println s!"UITSPLITSING van {clos.size} constanten naar module (eerste passende groep):"
      let mut cnt : Std.HashMap String (Nat × NameSet) := {}
      let mut per3 : Std.HashMap Name Nat := {}
      for c in clos do
        let m := moduleOf env c
        let lbl := match groups.find? (fun (_, ps) => ps.any (·.isPrefixOf m)) with
          | some (l, _) => l
          | none => if untrusted.any (·.isPrefixOf m) then "niet-vertrouwd, geen groep"
                    else "vertrouwd (Lean, Mathlib, pakketten)"
        let (n, ms) := cnt.getD lbl (0, {})
        cnt := cnt.insert lbl (n + 1, ms.insert m)
        if untrusted.any (·.isPrefixOf m) then
          per3 := per3.insert (prefix3 m) (per3.getD (prefix3 m) 0 + 1)
      let labels := groups.map (·.1) ++ ["niet-vertrouwd, geen groep", "vertrouwd (Lean, Mathlib, pakketten)"]
      let mut total := 0
      for l in labels do
        let (n, ms) := cnt.getD l (0, {})
        total := total + n
        IO.println s!"  {l}: {n} constanten uit {ms.size} modules"
      IO.println s!"  som: {total} (moet {clos.size} zijn)"
      IO.println "PER VOORVOEGSEL (3 delen, alleen niet-vertrouwd), aflopend:"
      let rows := per3.toArray.qsort fun a b => a.2 > b.2 || (a.2 == b.2 && a.1.lt b.1)
      for (p, n) in rows do
        IO.println s!"  {n}\t{p}"
    -- 6. zitten bepaalde constanten in de afsluiting?
    for h in hasArgs do
      let n := h.toName
      if clos.contains n then
        IO.println s!"IN AFSLUITING: {n} (module {moduleOf env n})"
      else if (env.constants.find? n).isSome then
        IO.println s!"NIET IN AFSLUITING: {n} (bestaat wel, module {moduleOf env n})"
      else
        IO.println s!"NIET IN AFSLUITING: {n} (bestaat niet in de geïmporteerde omgeving)"
  IO.println "KERNELAUDIT: OK"
  return 0
