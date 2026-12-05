/- IspUniv: alleen uitvoer (eigen, spoor A). Universums en axioma's; geen .olean. -/
import IspLink

/-! IspUniv: universums en axioma's van de koppeling (alleen uitvoer). -/

set_option pp.universes true
#check @InvariantSubspaceProblem.Invariant_subspace_problem
#check @OMA.disproof
#check @IspLink.check
#print IspStmt.Statement
example : ¬ (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{0}) := OMA.disproof.{0}
example : ¬ (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{1}) := OMA.disproof.{1}
example : ¬ (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{7}) := OMA.disproof.{7}
universe a b in
example : ¬ (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{max a b + 1}) := OMA.disproof.{max a b + 1}
#print axioms IspLink.check
#print axioms IspLink.direct
#print axioms OMA.disproof
#print axioms InvariantSubspaceProblem.Invariant_subspace_problem
