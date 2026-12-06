import FormalConjectures.Millennium.Poincare
import LtsP4N1

/-! Negatieve controle N1 (eigen): deze rfl moet falen (r. 7). -/
universe u

theorem LtsP4N1Eq.eq : (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{u}) = LtsP4N1.Stmt.{u} := rfl
