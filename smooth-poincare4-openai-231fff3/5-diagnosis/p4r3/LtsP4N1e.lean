import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Negatieve controle N1 bij variant e (eigen): moet falen, met een fout vanaf r. 6. -/
theorem LtsP4N1e.neg.{u} :
    PoincareConjecture.SmoothConjectureFor.{u} 4 ↔ LtsP4.SmoothConjectureFor.{u} 5 := by
  unfold PoincareConjecture.SmoothConjectureFor LtsP4.SmoothConjectureFor
  constructor
  · intro h M _ _ _ _ e
    exact h M e
  · intro h M _ _ _ _ e
    exact h M e
