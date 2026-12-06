import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Negatieve controle N1 bij variant b1 (eigen): moet falen, met een fout vanaf r. 6. -/
theorem LtsP4N1b1.neg.{u} :
    PoincareConjecture.SmoothConjectureFor.{u} 4 = LtsP4.SmoothConjectureFor.{u} 5 := by
  unfold PoincareConjecture.SmoothConjectureFor LtsP4.SmoothConjectureFor
  rfl
