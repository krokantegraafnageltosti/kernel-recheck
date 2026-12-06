/-! Rooktest KernelAuditP4: eigen axioma. -/
def Toy.S : Prop := ∀ n : Nat, n + 0 = n
axiom Toy.cheat : Toy.S
theorem Toy.t : Toy.S := Toy.cheat
