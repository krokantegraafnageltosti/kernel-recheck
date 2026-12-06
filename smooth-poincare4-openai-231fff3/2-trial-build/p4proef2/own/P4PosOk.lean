import P4NegStmt

/-! Positieve controle: een echt bewijs, zonder axioma's. -/
theorem P4PosOk.thm : P4Neg.Stmt := fun _ => rfl

#print axioms P4PosOk.thm
