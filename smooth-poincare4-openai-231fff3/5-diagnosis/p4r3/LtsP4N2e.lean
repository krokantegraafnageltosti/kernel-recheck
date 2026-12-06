import FormalConjectures.Millennium.Poincare
import LtsP4N2

/-! Negatieve controle N2 bij variant e (eigen): moet falen, met een fout vanaf r. 6. -/
theorem LtsP4N2e.neg.{u} :
    PoincareConjecture.SmoothConjectureFor.{u} 4 ↔ LtsP4N2.SmoothConjectureFor.{u} 4 := by
  unfold PoincareConjecture.SmoothConjectureFor LtsP4N2.SmoothConjectureFor
  constructor
  · intro h M _ _ _ _ e
    exact h M e
  · intro h M _ _ _ _ e
    exact h M e
