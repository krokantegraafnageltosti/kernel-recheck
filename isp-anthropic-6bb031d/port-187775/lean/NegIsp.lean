/- NegIsp: negatieve controle (eigen, spoor A). Zet de `sorry` van het skelet bewust in de afsluiting. -/
import IspStmt

/-! NegIsp: negatieve controle met de `sorry` van het skelet. -/

namespace NegIsp
universe u

theorem neg : type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{u} :=
  InvariantSubspaceProblem.Invariant_subspace_problem.{u}

end NegIsp
