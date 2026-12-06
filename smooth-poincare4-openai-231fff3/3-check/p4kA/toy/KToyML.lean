import Mathlib.Analysis.InnerProductSpace.PiL2
/-! Rooktest KernelAuditP4: Mathlib in de typeafsluiting, ppExpr zonder extensies. -/
def Toy.S : Prop := ∀ x : EuclideanSpace ℝ (Fin 2), ‖x‖ ≥ 0
theorem Toy.t : Toy.S := fun x => norm_nonneg x
