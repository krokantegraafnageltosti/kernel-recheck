/-
IspStmt: eigen, vertrouwde module (spoor A, 2026-12-04). Laadt het ECHTE bestand van formal-conjectures
(9097e2f, FormalConjectures/Wikipedia/InvariantSubspaceProblem.lean) en noemt de ontkenning van het type
van de bordstelling, per universum v. `type_of%` neemt alleen het type, niet het bewijs (dat is `sorry`).
-/
import FormalConjectures.Wikipedia.InvariantSubspaceProblem

/-! IspStmt: de ontkenning van de echte bordstelling als `Prop`, per universum. -/

namespace IspStmt

def Statement.{v} : Prop := ¬ (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{v})

end IspStmt
