import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Negatieve controle N1 bij variant a (eigen): moet falen, met een fout vanaf r. 6. -/
theorem LtsP4N1a.neg.{u} :
    PoincareConjecture.SmoothConjectureFor.{u} 4 = LtsP4.SmoothConjectureFor.{u} 5 := rfl
