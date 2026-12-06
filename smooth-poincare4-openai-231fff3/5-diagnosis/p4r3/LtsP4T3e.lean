import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 3e (eigen): A 4 ↔ B 4, zonder rfl op het geheel. -/
theorem LtsP4T3e.iff.{u} : PoincareConjecture.SmoothConjectureFor.{u} 4 ↔ LtsP4.SmoothConjectureFor.{u} 4 := by
  unfold PoincareConjecture.SmoothConjectureFor LtsP4.SmoothConjectureFor
  constructor
  · intro h M _ _ _ _ e
    exact h M e
  · intro h M _ _ _ _ e
    exact h M e

#print axioms LtsP4T3e.iff
