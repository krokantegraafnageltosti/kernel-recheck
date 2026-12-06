import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 2 (eigen): brug a, checkerkant, universum expliciet aan beide kanten. -/
universe u

theorem LtsP4R4.eq : (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{u}) = LtsP4.SmoothConjectureFor.{u} 4 := rfl

#print axioms LtsP4R4.eq
