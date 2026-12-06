import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 3b (eigen), variant delta: beide namen delta-openvouwen, dan rfl. -/
theorem LtsP4T3b2.eq.{u} : @PoincareConjecture.SmoothConjectureFor.{u} = @LtsP4.SmoothConjectureFor.{u} := by
  delta PoincareConjecture.SmoothConjectureFor LtsP4.SmoothConjectureFor
  rfl

#print axioms LtsP4T3b2.eq
