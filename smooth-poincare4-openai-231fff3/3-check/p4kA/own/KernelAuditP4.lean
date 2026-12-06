/-
KernelAuditP4 (eigen, poincare4 fase 3, 2026-12-05). Uitbreiding van KernelAudit 31727c75 (zelfde
afsluitingsalgoritme, zelfde kernelaanroep), zonder initializers (`withImportModules`, geen extensies).

Gebruik:
  lean --run KernelAuditP4.lean <Module>... --thm <Stelling> [--untrusted <prefix>...]
       [--challenge <ChallengeModule> <ChallengeStelling>] [--opaque-known <laatste naamdeel>...]
       [--has <naam>...] [--present <Module>...]

Wat het doet (elke regel heeft een vast voorvoegsel, het oordeel ligt deels bij het script):
 1. TYPE: type en universumparameters van de stelling (Expr.dbgToString en ppExpr).
 2. Eigen afsluiting via de constantentabel (als KernelAudit): ontbrekende constanten, axioma's (eigen
    berekening en volgens de .olean-gegevens), unsafe/partial, alle opaque-constanten in de afsluiting.
 3. OPAQUE-BEKEND: voor elk laatste naamdeel na --opaque-known: elke opaque-constante in de omgeving met dat
    laatste naamdeel (dus ook `private`), of hij in de afsluiting zit, module, type en waarde.
 4. TYPEAFSLUITING: de afsluiting van alleen het TYPE van de stelling; elke constante daarin die niet uit
    Init/Std/Lean of Mathlib komt (met module en soort), plus de directe imports van die modules.
 5. UITGEVOUWEN: het type met alle niet-Mathlib/Lean-definities uit stap 4 ontvouwen (delta + beta).
 6. Met --challenge: opent de challenge-module in een TWEEDE, aparte omgeving (dezelfde namen kunnen in
    beide voorkomen). Vergelijkt letterlijk (Expr-gelijkheid) het type van de challenge-stelling met dat van
    de stelling, en elke niet-Mathlib/Lean-constante uit de typeafsluiting van de challenge (type, waarde,
    universums) met de gelijknamige constante in de oplossing; Mathlib/Lean-constanten moeten in beide
    omgevingen bestaan met hetzelfde type. Daarna een kernelcontrole in de omgeving van de oplossing: de
    niet-Mathlib/Lean-constanten van de challenge worden onder het voorvoegsel `KernelAuditP4.C` opnieuw
    toegevoegd (de kernel controleert ze), en `KernelAuditP4.check : <challengetype, hernoemd> := <stelling>`
    moet door de kernel.
Exitcode 0 alleen als: geen ontbrekende constanten, geen unsafe/partial, axioma's binnen propext,
Classical.choice, Quot.sound, eigen berekening = .olean-gegevens, en (met --challenge) letterlijk gelijk
en kernel akkoord.
-/
import Lean
open Lean Meta

def allowed : List Name := [``propext, ``Classical.choice, ``Quot.sound]

partial def closureFrom (env : Environment) (roots : Array Name) : IO (NameSet × NameSet) := do
  let mut seen : NameSet := {}
  let mut missing : NameSet := {}
  let mut todo : Array Name := roots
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

def splitAt (marker : String) (args : List String) : List String × List String :=
  match args.idxOf? marker with
  | some i => (args.take i, args.drop (i + 1))
  | none => (args, [])

def kind : ConstantInfo → String
  | .axiomInfo _ => "axiom" | .defnInfo _ => "def" | .thmInfo _ => "thm" | .opaqueInfo _ => "opaque"
  | .quotInfo _ => "quot" | .inductInfo _ => "inductive" | .ctorInfo _ => "ctor" | .recInfo _ => "rec"

/-- Lean-kern en Mathlib (de groepen die als vertrouwd gelden voor de typeafsluiting). -/
def groupOf (m : Name) : String :=
  let r := m.getRoot
  if r == `Init || r == `Std || r == `Lean then "Lean-kern"
  else if r == `Mathlib then "Mathlib"
  else if [`Batteries, `Aesop, `Qq, `ProofWidgets, `Plausible, `LeanSearchClient, `ImportGraph].contains r then
    "Mathlib-afhankelijkheid"
  else "overig"

def lastStr (n : Name) : String :=
  match n with
  | .str _ s => s
  | .num p _ => lastStr p
  | .anonymous => ""

def runMeta (env : Environment) (x : MetaM α) (explicit : Bool := false) : IO α := do
  let opts : Options := maxHeartbeats.set ({} : Options) 0
  let opts := pp.explicit.set opts explicit
  let opts := pp.deepTerms.threshold.set opts 1000000
  let opts := pp.proofs.set opts true
  let opts := pp.universes.set opts true
  let ctx : Core.Context := { fileName := "<kernelauditp4>", fileMap := default, options := opts, maxHeartbeats := 0 }
  let (a, _) ← (x.run' {}).toIO ctx {env := env}
  return a

def pp (env : Environment) (e : Expr) (explicit : Bool := false) : IO String := do
  try
    let f ← runMeta env (PrettyPrinter.ppExpr e) explicit
    return f.pretty 160
  catch ex => return s!"(ppExpr faalde: {ex})"

def clip (s : String) (n : Nat := 4000) : String :=
  if s.length ≤ n then s else String.ofList (s.toList.take n) ++ s!" … ({s.length} tekens, ingekort)"

def hashStr (s : String) : UInt64 := hash s

/-- Ontvouw alle constanten in `names` (met hun waarde), herhaald, met beta-reductie. -/
partial def unfoldNames (env : Environment) (names : NameSet) (e : Expr) (fuel : Nat := 50) : Expr :=
  if fuel == 0 then e else
  let e' := e.replace fun x => match x with
    | .const n ls =>
      if names.contains n then
        match env.constants.find? n with
        | some (.defnInfo v) => some (v.value.instantiateLevelParams v.levelParams ls)
        | _ => none
      else none
    | _ => none
  let e' := e'.headBeta
  let e' := betaAll e'
  if e' == e then e else unfoldNames env names e' (fuel - 1)
where
  betaAll (e : Expr) : Expr := e.replace fun x => if x.isHeadBetaTarget then some (betaAll x.headBeta) else none

def renameC (names : NameSet) (e : Expr) : Expr :=
  e.replace fun x => match x with
    | .const n ls => if names.contains n then some (.const (`KernelAuditP4.C ++ n) ls) else none
    | _ => none

unsafe def main (args : List String) : IO UInt32 := do
  let (args, presArgs) := splitAt "--present" args
  let (args, hasArgs) := splitAt "--has" args
  let (args, opqArgs) := splitAt "--opaque-known" args
  let (args, chArgs) := splitAt "--challenge" args
  let (args, untrArgs) := splitAt "--untrusted" args
  let (mods, thmArgs) := splitAt "--thm" args
  let [thmS] := thmArgs | IO.eprintln "gebruik: <Module>... --thm <Stelling> [...]"; return 2
  if mods.isEmpty then IO.eprintln "geen modules"; return 2
  let thm := thmS.toName
  let untrusted := untrArgs.map String.toName
  initSearchPath (← findSysroot)
  let imports := (mods.map fun m => ({module := m.toName} : Import)).toArray
  Lean.withImportModules imports {} fun env => do
    let mut ok := true
    IO.println s!"modules geïmporteerd: {env.header.moduleNames.size}"
    let some tci := env.constants.find? thm | throw <| .userError s!"{thm} niet gevonden"
    IO.println s!"STELLING {thm} soort {kind tci} module {moduleOf env thm} levelParams={tci.levelParams}"
    IO.println s!"TYPE-DBG {tci.type.dbgToString}"
    IO.println s!"TYPE-PP {(← pp env tci.type).replace "\n" "\n  | "}"
    -- 2. afsluiting
    let (clos, miss) ← closureFrom env #[thm]
    let axs := (clos.toList.filter fun c => match env.constants.find? c with
      | some (.axiomInfo _) => true | _ => false).toArray.qsort Name.lt
    let fromU := clos.toList.filter fun c => untrusted.any (·.isPrefixOf (moduleOf env c))
    IO.println s!"AFSLUITING {clos.size} constanten, waarvan {fromU.length} uit de niet-vertrouwde voorvoegsels {untrusted}"
    IO.println s!"ONTBREKEND {miss.toList}"
    IO.println s!"AXIOMA'S (eigen berekening): {axs}"
    let (viaExt, _) ← (Lean.collectAxioms thm : CoreM (Array Name)).toIO
      {fileName := "<kernelauditp4>", fileMap := default} {env := env}
    let viaExt := viaExt.qsort Name.lt
    IO.println s!"AXIOMA'S (.olean-gegevens, #print axioms): {viaExt}"
    let unsafeOrPartial := clos.toList.filter fun c => match env.constants.find? c with
      | some ci => ci.isUnsafe || ci.isPartial | none => false
    IO.println s!"UNSAFE/PARTIAL {unsafeOrPartial}"
    let opqs := (clos.toList.filter fun c => match env.constants.find? c with
      | some (.opaqueInfo _) => true | _ => false).toArray.qsort Name.lt
    let mut opqByGroup : Std.HashMap String Nat := {}
    for c in opqs do
      let g := groupOf (moduleOf env c)
      opqByGroup := opqByGroup.insert g (opqByGroup.getD g 0 + 1)
    IO.println s!"OPAQUE-IN-AFSLUITING {opqs.size} (per groep: {opqByGroup.toList})"
    for c in opqs do
      let m := moduleOf env c
      if groupOf m != "Lean-kern" then
        IO.println s!"OPAQUE {c} module {m} groep {groupOf m}"
    unless miss.isEmpty && unsafeOrPartial.isEmpty && axs.all allowed.contains do ok := false
    unless viaExt.toList == axs.toList do
      IO.println "LET OP: .olean-axiomagegevens wijken af van eigen berekening"; ok := false
    -- 3. bekende opaques
    for o in opqArgs do
      let hits := env.constants.toList.filter fun (n, ci) => lastStr n == o && (match ci with | .opaqueInfo _ => true | _ => false)
      if hits.isEmpty then IO.println s!"OPAQUE-BEKEND {o}: geen opaque-constante met dit laatste naamdeel in de omgeving"
      for (n, ci) in hits do
        let inC := clos.contains n
        IO.println s!"OPAQUE-BEKEND {o}: {n} module {moduleOf env n} in-afsluiting {if inC then "JA" else "nee"} levelParams={ci.levelParams}"
        IO.println s!"  type: {clip ((← pp env ci.type).replace "\n" " ")}"
        match ci with
        | .opaqueInfo v =>
          let vs := (← pp env v.value).replace "\n" " "
          IO.println s!"  waarde: {clip vs}"
          IO.println s!"  waarde-dbg-hash: {hashStr v.value.dbgToString} isUnsafe={v.isUnsafe}"
        | _ => pure ()
    -- 4. typeafsluiting
    let (tclos, tmiss) ← closureFrom env tci.type.getUsedConstants
    let direct := tci.type.getUsedConstants.toList.eraseDups
    IO.println s!"TYPE-DIRECT {direct.length} constanten: {direct}"
    let mut tg : Std.HashMap String Nat := {}
    let mut other : Array Name := #[]
    let mut depMods : NameSet := {}
    for c in tclos do
      let g := groupOf (moduleOf env c)
      tg := tg.insert g (tg.getD g 0 + 1)
      if g == "overig" then other := other.push c
      if g == "Mathlib-afhankelijkheid" then depMods := depMods.insert (moduleOf env c)
    other := other.qsort Name.lt
    IO.println s!"TYPEAFSLUITING {tclos.size} constanten, ontbrekend {tmiss.toList}; per groep: {tg.toList}"
    IO.println s!"TYPEAFSLUITING-AFHANKELIJKHEDEN modules: {(depMods.toList.toArray.qsort Name.lt).toList}"
    let mut otherMods : NameSet := {}
    for c in other do
      let m := moduleOf env c
      otherMods := otherMods.insert m
      let k := match env.constants.find? c with | some ci => kind ci | none => "?"
      IO.println s!"TYPE-NIET-MATHLIB {c} soort {k} module {m} groep {groupOf m} direct-in-type {if direct.contains c then "ja" else "nee"}"
    for m in otherMods.toList do
      match env.header.moduleNames.idxOf? m with
      | some i => IO.println s!"IMPORTS {m} := {(env.header.moduleData[i]!.imports.map (·.module)).toList}"
      | none => IO.println s!"IMPORTS {m} ONTBREEKT"
    for c in other do
      if let some (.defnInfo v) := env.constants.find? c then
        IO.println s!"DEF {c} levelParams={v.levelParams}"
        IO.println s!"  type: {(← pp env v.type).replace "\n" "\n  | "}"
        IO.println s!"  waarde: {(← pp env v.value).replace "\n" "\n  | "}"
    -- 5. uitgevouwen type
    let otherSet := other.foldl (fun s n => s.insert n) ({} : NameSet)
    let unf := unfoldNames env otherSet tci.type
    let left := unf.getUsedConstants.toList.filter otherSet.contains
    IO.println s!"UITGEVOUWEN (resterende niet-Mathlib-constanten: {left}):"
    IO.println s!"  | {(← pp env unf).replace "\n" "\n  | "}"
    IO.println s!"UITGEVOUWEN-EXPLICIET (pp.explicit):"
    IO.println s!"  | {(← pp env unf true).replace "\n" "\n  | "}"
    IO.println s!"UITGEVOUWEN-DBG {unf.dbgToString}"
    for p in presArgs do
      IO.println s!"AANWEZIG {p} {if env.header.moduleNames.contains p.toName then "ja" else "nee"}"
    for h in hasArgs do
      let n := h.toName
      if clos.contains n then IO.println s!"IN AFSLUITING: {n} (module {moduleOf env n})"
      else if (env.constants.find? n).isSome then IO.println s!"NIET IN AFSLUITING: {n} (bestaat wel, module {moduleOf env n})"
      else IO.println s!"NIET IN AFSLUITING: {n} (bestaat niet in de geïmporteerde omgeving)"
    -- 6. challenge
    match chArgs with
    | [] => pure ()
    | [cm, ct] =>
      let ctN := ct.toName
      let chOk ← Lean.withImportModules #[{module := cm.toName}] {} fun cenv => do
        let mut ok := true
        IO.println s!"CHALLENGE-OMGEVING {cm}: {cenv.header.moduleNames.size} modules"
        let some cci := cenv.constants.find? ctN | throw <| .userError s!"{ctN} niet in de challenge"
        IO.println s!"CHALLENGE-TYPE-DBG {cci.type.dbgToString}"
        IO.println s!"CHALLENGE levelParams={cci.levelParams}"
        let lit := cci.type == tci.type && cci.levelParams == tci.levelParams
        IO.println s!"LETTERLIJK-TYPE {if lit then "GELIJK" else "VERSCHILLEND"} (Expr-gelijkheid, universums {cci.levelParams} / {tci.levelParams})"
        unless lit do ok := false
        let (cclos, cmiss) ← closureFrom cenv cci.type.getUsedConstants
        unless cmiss.isEmpty do IO.println s!"CHALLENGE-ONTBREKEND {cmiss.toList}"; ok := false
        let mut cother : Array Name := #[]
        let mut nTrusted := 0
        let mut trustedBad : Array Name := #[]
        for c in cclos do
          let g := groupOf (moduleOf cenv c)
          if g == "Lean-kern" || g == "Mathlib" || g == "Mathlib-afhankelijkheid" then
            nTrusted := nTrusted + 1
            match cenv.constants.find? c, env.constants.find? c with
            | some a, some b =>
              unless a.type == b.type && a.levelParams == b.levelParams && kind a == kind b do trustedBad := trustedBad.push c
            | _, _ => trustedBad := trustedBad.push c
          else cother := cother.push c
        cother := cother.qsort Name.lt
        IO.println s!"CHALLENGE-TYPEAFSLUITING {cclos.size} constanten; Lean/Mathlib/afhankelijkheden {nTrusted}, waarvan niet gelijk of ontbrekend in de oplossing: {trustedBad.size} {(trustedBad.toList.take 20)}"
        unless trustedBad.isEmpty do ok := false
        for c in cother do
          let some a := cenv.constants.find? c | continue
          let same ← match env.constants.find? c with
            | some b =>
              let valEq := match a, b with
                | .defnInfo x, .defnInfo y => x.value == y.value
                | .thmInfo _, .thmInfo _ => true
                | .opaqueInfo x, .opaqueInfo y => x.value == y.value
                | .inductInfo _, .inductInfo _ => false  -- niet verwacht; als verschillend melden
                | _, _ => false
              pure (a.type == b.type && a.levelParams == b.levelParams && kind a == kind b && valEq)
            | none => pure false
          IO.println s!"CHALLENGE-NIET-MATHLIB {c} soort {kind a} module {moduleOf cenv c}: {if same then "GELIJK aan de oplossing (type, waarde, universums)" else "VERSCHILLEND of ontbreekt in de oplossing"}"
          unless same do ok := false
        -- kernelcontrole in de oplossing
        let cset := cother.foldl (fun s n => s.insert n) ({} : NameSet)
        let mut kenv := env.toKernelEnv
        let mut kok := true
        -- volgorde: afhankelijkheden eerst (eenvoudig: herhaal tot alles erin zit)
        let mut pending := cother.toList
        let mut rounds := 0
        while !pending.isEmpty && rounds < 100 do
          rounds := rounds + 1
          let mut next := []
          for c in pending do
            let some a := cenv.constants.find? c | continue
            let deps := (a.type.getUsedConstants ++ (match a with | .defnInfo v => v.value.getUsedConstants | _ => #[])).filter cset.contains
            if deps.any (fun d => d != c && pending.contains d) then next := next ++ [c]; continue
            match a with
            | .defnInfo v =>
              let nn : Name := `KernelAuditP4.C ++ c
              let dv : DefinitionVal := { name := nn, levelParams := v.levelParams, type := renameC cset v.type, value := renameC cset v.value, hints := v.hints, safety := .safe }
              let decl := Declaration.defnDecl dv
              match kenv.addDeclCore 0 0 decl (cancelTk? := none) with
              | .ok ke => kenv := ke; IO.println s!"KERNEL-KOPIE {c}: toegevoegd als KernelAuditP4.C.{c}"
              | .error e => IO.println s!"KERNEL-KOPIE {c} WEIGERT: {← (e.toMessageData {}).toString}"; kok := false
            | _ => IO.println s!"KERNEL-KOPIE {c}: soort {kind a} niet ondersteund"; kok := false
          pending := next
        unless pending.isEmpty do IO.println s!"KERNEL-KOPIE niet geordend: {pending}"; kok := false
        if kok then
          let lvls := tci.levelParams.map Level.param
          let tv : TheoremVal := { name := `KernelAuditP4.check, levelParams := tci.levelParams, type := renameC cset cci.type, value := mkConst thm lvls }
          let decl := Declaration.thmDecl tv
          match kenv.addDeclCore 0 0 decl (cancelTk? := none) with
          | .ok _ => IO.println s!"KERNEL: {thm} heeft het (hernoemde) type van {ctN} uit {cm} (geaccepteerd)"
          | .error e => IO.println s!"KERNEL WEIGERT: {← (e.toMessageData {}).toString}"; kok := false
        unless kok do ok := false
        return ok
      unless chOk do ok := false
    | _ => throw <| .userError "--challenge verwacht <Module> <Stelling>"
    if ok then IO.println "KERNELAUDITP4: OK" else IO.println "KERNELAUDITP4: NIET OK"
    return (if ok then 0 else 1)
