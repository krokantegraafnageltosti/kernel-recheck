import Lean

/-! Eigen hulp (alleen Lean): `#lts_univ naam` toont de universumparameters van een declaratie,
haar type met `pp.universes`, en elke constante in het type met haar universumargumenten. -/

open Lean Meta Elab Command

namespace LtsUniv

partial def consts (e : Expr) (acc : Array (Name × List Level)) : Array (Name × List Level) :=
  match e with
  | .const n ls => if acc.contains (n, ls) then acc else acc.push (n, ls)
  | .app f x => consts x (consts f acc)
  | .lam _ t b _ | .forallE _ t b _ => consts b (consts t acc)
  | .letE _ t v b _ => consts b (consts v (consts t acc))
  | .mdata _ b | .proj _ _ b => consts b acc
  | _ => acc

elab "#lts_univ " id:ident : command => do
  let n := id.getId
  let some ci := (← getEnv).find? n | throwError "LTSUNIV {n}: ONTBREEKT"
  let ty := ci.type
  let fmt ← liftTermElabM <| withOptions (fun o => (pp.universes.set o true)) <| ppExpr ty
  let cs := consts ty #[]
  let top := cs.filter fun (c, _) => !c.isInternal
  let csStr := String.intercalate "; " (top.toList.map fun (c, ls) => s!"{c}.\{{String.intercalate ", " (ls.map toString)}}")
  logInfo m!"LTSUNIV {n}\n  levelParams = {ci.levelParams}\n  type (pp.universes) = {fmt}\n  constanten met universa: {csStr}"

end LtsUniv
