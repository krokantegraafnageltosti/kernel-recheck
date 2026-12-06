import FormalConjectures.Millennium.Poincare
import LtsP4N2

/-! Negatieve controle N2 (eigen): deze rfl moet falen (r. 7). -/
universe u

theorem LtsP4N2Eq.eq : (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{u}) = LtsP4N2.Stmt.{u} := rfl
