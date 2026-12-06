import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 3, N1 (eigen): dimensie 5 rechts; moet falen. -/
universe u

theorem LtsP4R4N1.neg : (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{u}) = LtsP4.SmoothConjectureFor.{u} 5 := rfl
