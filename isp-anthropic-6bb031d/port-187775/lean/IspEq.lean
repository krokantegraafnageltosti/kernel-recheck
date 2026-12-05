/-
IspEq (eigen, spoor A): de leesbare kopie LtsIsp (alleen Mathlib) is gelijkwaardig aan de echte bordstelling,
per universum u. Geen automatisering: velden worden een voor een doorgegeven, zodat elk verschil in een
hypothese of veld een typefout geeft.
-/
import FormalConjectures.Wikipedia.InvariantSubspaceProblem
import LtsIsp

/-! IspEq: de leesbare kopie is gelijkwaardig aan de echte bordstelling. -/

namespace IspEq
universe u

theorem eq_main :
    (type_of% @InvariantSubspaceProblem.Invariant_subspace_problem.{u}) ↔
      (type_of% @LtsIsp.Invariant_subspace_problem.{u}) := by
  constructor
  · intro h _ _ _ _ _ hdim T
    obtain ⟨c⟩ := h hdim T
    exact ⟨⟨c.toSubspace, c.ne_bot, c.ne_top, c.is_closed, c.is_fixed⟩⟩
  · intro h _ _ _ _ _ hdim T
    obtain ⟨c⟩ := h hdim T
    exact ⟨⟨c.toSubspace, c.ne_bot, c.ne_top, c.is_closed, c.is_fixed⟩⟩

end IspEq

#print axioms IspEq.eq_main
