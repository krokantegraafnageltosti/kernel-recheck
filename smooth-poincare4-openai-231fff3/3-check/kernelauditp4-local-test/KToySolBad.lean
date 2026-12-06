/-! Rooktest KernelAuditP4: oplossing met een andere definitie (0 + n in plaats van n + 0). -/
def Toy.S : Prop := ∀ n : Nat, 0 + n = n
theorem Toy.t : Toy.S := fun n => Nat.zero_add n
