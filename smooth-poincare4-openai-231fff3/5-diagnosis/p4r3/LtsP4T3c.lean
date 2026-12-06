import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 3c (eigen): with_unfolding_all rfl. -/
theorem LtsP4T3c.eq.{u} : @PoincareConjecture.SmoothConjectureFor.{u} = @LtsP4.SmoothConjectureFor.{u} := by
  with_unfolding_all rfl

#print axioms LtsP4T3c.eq
