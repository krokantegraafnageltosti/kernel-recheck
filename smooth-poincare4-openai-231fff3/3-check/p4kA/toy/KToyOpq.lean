/-! Rooktest KernelAuditP4: opaque (openbaar en private) en partial. -/
opaque Toy.o : Nat := 3
private opaque po : Nat := 4
def Toy.usePo : Nat := po
partial def Toy.loop (n : Nat) : Nat := Toy.loop n
