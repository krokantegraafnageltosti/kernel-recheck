import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Stap 3b (eigen), variant unfold: funext, beide namen openvouwen, dan rfl. -/
theorem LtsP4T3b1.eq.{u} : @PoincareConjecture.SmoothConjectureFor.{u} = @LtsP4.SmoothConjectureFor.{u} := by
  funext n
  unfold PoincareConjecture.SmoothConjectureFor LtsP4.SmoothConjectureFor
  rfl

#print axioms LtsP4T3b1.eq
