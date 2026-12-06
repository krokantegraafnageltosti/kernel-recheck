import KToyOpq
/-! Rooktest KernelAuditP4: oplossing, zelfde definitie, echt bewijs via de opaques. -/
def Toy.S : Prop := ∀ n : Nat, n + 0 = n
theorem Toy.t : Toy.S := fun n => (fun (_ _ : Nat) => (rfl : n + 0 = n)) Toy.o Toy.usePo
