import FormalConjectures.Millennium.Poincare
import LtsP4

/-! Formulering voor KernelAudit (eigen): het type van de echte bordstelling is gelijk aan de kopie. -/
def LtsP4Eq.Stmt.{v} : Prop :=
  (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four.{v}) = LtsP4.SmoothConjectureFor.{v} 4
