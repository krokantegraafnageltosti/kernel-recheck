/-
LtsIsp: leesbare kopie van de bordformulering (eigen, spoor A, 2026-12-04). Importeert alleen Mathlib.
Regels 31-51 van formal-conjectures 9097e2f, FormalConjectures/Wikipedia/InvariantSubspaceProblem.lean
(sha256 d0bd49d6…2460), letterlijk; alleen de regel `@[category research open, AMS 47]` is weggelaten
(dat attribuut komt uit FormalConjecturesUtil). De `sorry` hieronder is die van het skelet: alleen het TYPE
van `LtsIsp.Invariant_subspace_problem` wordt gebruikt (in IspEq.eq_main).
-/
import Mathlib

/-! LtsIsp: leesbare kopie van de bordformulering. -/

namespace LtsIsp

variable {H : Type*} [NormedAddCommGroup H]

/-- `ClosedInvariantSubspace T` is the type of non-trivial (different from `H` and `{0}`) closed
subspaces of a complex vector space `H` that are invariant under the action of linear map `T`. -/
structure ClosedInvariantSubspace [Module ℂ H] (T : H →L[ℂ] H) where
  toSubspace : Submodule ℂ H
  ne_bot : toSubspace ≠ ⊥
  ne_top : toSubspace ≠ ⊤
  is_closed : IsClosed (toSubspace : Set H)
  is_fixed : toSubspace.map T.toLinearMap ≤ toSubspace

/--
Show that every bounded linear operator `T : H → H` on a separable Hilbert space `H` of dimension
at least 2 has a non-trivial closed `T`-invariant subspace: a closed linear subspace `W` of `H`,
which is different from `H` and from `{0}`, such that `T ( W ) ⊂ W`. One needs the assumption that
the dimension of `H` is at least 2 because otherwise any subspace would be either `H` or `{0}`. -/
theorem Invariant_subspace_problem [InnerProductSpace ℂ H] [TopologicalSpace.SeparableSpace H]
    [CompleteSpace H] (hdim : 2 ≤ Module.rank ℂ H) (T : H →L[ℂ] H) :
    Nonempty (ClosedInvariantSubspace T) := by
  sorry

end LtsIsp
