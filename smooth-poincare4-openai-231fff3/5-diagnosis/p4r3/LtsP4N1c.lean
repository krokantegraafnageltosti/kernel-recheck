import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Negatieve controle N1 bij variant c (eigen): moet falen, met een fout vanaf r. 6. -/
theorem LtsP4N1c.neg.{u} :
    PoincareConjecture.SmoothConjectureFor.{u} 4 = LtsP4.SmoothConjectureFor.{u} 5 := by
  with_unfolding_all rfl
