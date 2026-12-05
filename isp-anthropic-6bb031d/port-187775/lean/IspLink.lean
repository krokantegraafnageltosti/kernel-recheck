/-
IspLink: koppelmodule (eigen, spoor A, 2026-12-04). De kernel moet aanvaarden dat het bewijs uit de port
(OMA.disproof, module IspPort = PR #187775 ongewijzigd) het type "niet (type_of% van de echte
Invariant_subspace_problem)" heeft, universumpolymorf in u (dus voor elk universum).
-/
import IspStmt
import IspPort

/-! IspLink: koppelt `OMA.disproof` (port) aan `IspStmt.Statement`. -/

namespace IspLink
universe u

theorem check : IspStmt.Statement.{u} := OMA.disproof.{u}

theorem direct : ¬ (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{u}) := OMA.disproof.{u}

end IspLink
