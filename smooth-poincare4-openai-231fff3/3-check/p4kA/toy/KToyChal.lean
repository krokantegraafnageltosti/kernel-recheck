/-! Rooktest KernelAuditP4: challenge (zelfde namen als KToySol), met sorry. -/
def Toy.S : Prop := ∀ n : Nat, n + 0 = n
theorem Toy.t : Toy.S := by sorry
