import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 2, tegenproef (eigen): .{u} links, .{v} rechts; moet falen. -/
universe u v

theorem LtsP4R4T.neg : (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{u}) = LtsP4.SmoothConjectureFor.{v} 4 := rfl
