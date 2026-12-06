/-! Rooktest KernelAuditP4: challenge met een ander stellingtype (S ∧ True). -/
def Toy.S : Prop := ∀ n : Nat, n + 0 = n
theorem Toy.t : Toy.S ∧ True := by sorry
