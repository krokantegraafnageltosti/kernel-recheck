import Lean

/-! Eigen diagnosehulp (alleen Lean): `#lts_diag A B "label"` vergelijkt twee definities.
Schrijft pp.all/raw-uitschrift naar $LTS_DIAG_DIR/<label>.<A|B>.{ppall,raw}.txt,
somt de structurele verschillen op en toetst per binder isDefEq (standaard en `all`) en de kernel. -/

open Lean Meta Elab Command

namespace LtsDiag

def kindStr : ConstantInfo → String
  | .defnInfo d => s!"defnInfo (definitie met waarde), hints {match d.hints with | .opaque => "opaque" | .abbrev => "abbrev" | .regular h => s!"regular {h}"}, safety {repr d.safety}"
  | .thmInfo _ => "thmInfo" | .opaqueInfo _ => "opaqueInfo (zonder zichtbare waarde)"
  | .axiomInfo _ => "axiomInfo (zonder waarde)" | .quotInfo _ => "quotInfo"
  | .inductInfo _ => "inductInfo" | .ctorInfo _ => "ctorInfo" | .recInfo _ => "recInfo"

def redStr : ReducibilityStatus → String
  | .reducible => "reducible" | .semireducible => "semireducible (standaard)"
  | .irreducible => "irreducible" | .instanceReducible => "instanceReducible" | .implicitReducible => "implicitReducible"

/-- Structurele verschillen (hoogstens `max`), met pad. -/
partial def diffs (a b : Expr) (path : String) (acc : Array (String × Expr × Expr)) (max : Nat := 40) :
    Array (String × Expr × Expr) := Id.run do
  if acc.size ≥ max || a == b then return acc
  match a, b with
  | .app f1 x1, .app f2 x2 =>
      let acc := diffs f1 f2 (path ++ ".f") acc max
      diffs x1 x2 (path ++ ".x") acc max
  | .forallE _ t1 b1 i1, .forallE _ t2 b2 i2 =>
      let acc := if i1 != i2 then acc.push (path ++ " [binderinfo]", a, b) else acc
      let acc := diffs t1 t2 (path ++ ".∀t") acc max
      diffs b1 b2 (path ++ ".∀b") acc max
  | .lam _ t1 b1 i1, .lam _ t2 b2 i2 =>
      let acc := if i1 != i2 then acc.push (path ++ " [binderinfo]", a, b) else acc
      let acc := diffs t1 t2 (path ++ ".λt") acc max
      diffs b1 b2 (path ++ ".λb") acc max
  | .mdata _ e1, _ => diffs e1 b (path ++ ".md₁") acc max
  | _, .mdata _ e2 => diffs a e2 (path ++ ".md₂") acc max
  | _, _ => acc.push (path, a, b)

def ppAll (e : Expr) : MetaM Format :=
  withOptions (fun o => o |>.setBool `pp.all true |>.setBool `pp.universes true
     |>.setBool `pp.explicit true |>.setBool `pp.instances true |>.set `pp.deepTerms.threshold (100000 : Nat)
     |>.setBool `pp.proofs true |>.set `format.width (100 : Nat)) (ppExpr e)

def kernelDefEq (a b : Expr) : MetaM String := do
  let env ← getEnv
  let lctx ← getLCtx
  match Kernel.isDefEq env lctx a b with
  | .ok true => return "kernel: gelijk"
  | .ok false => return "kernel: NIET gelijk"
  | .error _ => return "kernel: fout"

def cmp (what : String) (a b : Expr) : MetaM Unit := do
  let syn := a == b
  let d1 ← withNewMCtxDepth (isDefEq a b)
  let d2 ← withNewMCtxDepth (withTransparency .all (isDefEq a b))
  let k ← kernelDefEq a b
  logInfo m!"{what}: syntactisch {if syn then "gelijk" else "VERSCHILLEND"}; isDefEq (standaard) {d1}; isDefEq (all) {d2}; {k}"

def run (nA nB : Name) (label : String) : CommandElabM Unit := liftTermElabM do
  let env ← getEnv
  let dir := (← IO.getEnv "LTS_DIAG_DIR").getD "."
  let mut vals : Array Expr := #[]
  for (tag, n) in [("A", nA), ("B", nB)] do
    let some ci := env.find? n | throwError "{n} niet gevonden"
    let st ← getReducibilityStatus n
    let modName := match env.getModuleIdxFor? n with
      | some i => env.header.moduleNames[i.toNat]!
      | none => `«(dit bestand)»
    let attrs := [("reducible", ← isReducible n), ("irreducible", ← isIrreducible n),
                  ("instance", isInstanceCore env n)]
    logInfo m!"[{label}] {tag} = {n}: {kindStr ci}; levelParams {ci.levelParams}; reducibility {redStr st}; \
      module {modName}; hasValue {ci.hasValue}; {attrs}"
    let some v := ci.value? (allowOpaque := true) | do logInfo m!"{n}: geen waarde zichtbaar"; continue
    let v := v.instantiateLevelParams ci.levelParams (ci.levelParams.map (fun _ => mkLevelParam `u))
    vals := vals.push v
    IO.FS.writeFile s!"{dir}/{label}.{tag}.ppall.txt" ((← ppAll v).pretty ++ "\n")
    IO.FS.writeFile s!"{dir}/{label}.{tag}.raw.txt" (toString v ++ "\n")
    IO.FS.writeFile s!"{dir}/{label}.{tag}.type.ppall.txt" ((← ppAll ci.type).pretty ++ "\n")
  unless vals.size == 2 do return
  let (vA, vB) := (vals[0]!, vals[1]!)
  logInfo m!"[{label}] waarden syntactisch gelijk (==): {vA == vB}; Expr.equal: {vA.equal vB}"
  let ds := diffs vA vB "" #[]
  logInfo m!"[{label}] aantal structurele verschillen (max 40): {ds.size}"
  for (p, a, b) in ds do
    logInfo m!"[{label}] verschil op {p}:\n  A: {← ppAll a}\n  B: {← ppAll b}\n  A raw: {a}\n  B raw: {b}"
  -- per binder, bij n := 4
  let n4 := mkNatLit 4
  let bA ← whnfCore (vA.beta #[n4])
  let bB ← whnfCore (vB.beta #[n4])
  cmp s!"[{label}] hele lichaam bij n=4" bA bB
  forallTelescope bA fun xs bodyA => do
    let mut eB := bB
    for i in [:xs.size] do
      let tA ← inferType xs[i]!
      match eB with
      | .forallE _ tB rest _ =>
          let tB := tB.instantiateRev (xs.extract 0 i)
          cmp s!"[{label}] binder {i} (A: {← ppExpr tA})" tA tB
          let gA := tA.getAppArgs; let gB := tB.getAppArgs
          if tA.getAppFn == tB.getAppFn && gA.size == gB.size then
            for j in [:gA.size] do
              cmp s!"[{label}]   binder {i}, argument {j} (A: {← ppExpr gA[j]!})" gA[j]! gB[j]!
          eB := rest
      | _ => logInfo m!"[{label}] B heeft geen binder {i}"
    let cB := eB.instantiateRev xs
    cmp s!"[{label}] conclusie (A: {← ppExpr bodyA})" bodyA cB
    if bodyA.isAppOf ``Nonempty && cB.isAppOf ``Nonempty then
      let dA := bodyA.appArg!; let dB := cB.appArg!
      let aA := dA.getAppArgs; let aB := dB.getAppArgs
      if aA.size == aB.size then
        for j in [:aA.size] do
          cmp s!"[{label}]   Diffeomorph-argument {j} (A: {← ppExpr aA[j]!})" aA[j]! aB[j]!

elab "#lts_diag " a:ident b:ident l:str : command => do
  let nA ← liftCoreM <| realizeGlobalConstNoOverloadWithInfo a
  let nB ← liftCoreM <| realizeGlobalConstNoOverloadWithInfo b
  run nA nB l.getString

end LtsDiag
