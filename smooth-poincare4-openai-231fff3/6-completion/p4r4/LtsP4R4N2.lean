import FormalConjectures.Millennium.Poincare
import LtsP4N2

/-! Stap 3, N2 (eigen): kopie zonder [T2Space M] rechts; moet falen. -/
universe u

theorem LtsP4R4N2.neg : (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{u}) = LtsP4N2.SmoothConjectureFor.{u} 4 := rfl
