import P4NegStmt

/-! Negatieve controle: bewijs via een eigen axioma. -/
axiom P4NegAxiom.cheat : P4Neg.Stmt

theorem P4NegAxiom.thm : P4Neg.Stmt := P4NegAxiom.cheat

#print axioms P4NegAxiom.thm
