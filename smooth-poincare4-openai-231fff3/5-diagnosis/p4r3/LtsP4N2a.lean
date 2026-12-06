import FormalConjectures.Millennium.Poincare
import LtsP4N2

/-! Negatieve controle N2 bij variant a (eigen): moet falen, met een fout vanaf r. 6. -/
theorem LtsP4N2a.neg.{u} :
    PoincareConjecture.SmoothConjectureFor.{u} 4 = LtsP4N2.SmoothConjectureFor.{u} 4 := rfl
