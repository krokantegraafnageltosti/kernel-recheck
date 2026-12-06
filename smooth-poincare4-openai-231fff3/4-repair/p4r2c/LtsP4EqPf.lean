import LtsP4Eq

/-! Brug a, checkerkant (eigen): `rfl` tegen `type_of%` van de echte bordstelling, voor een vrij universum. -/
universe u

theorem LtsP4EqPf.eq : LtsP4Eq.Stmt.{u} := rfl

theorem LtsP4EqPf.eqDirect :
    (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four) = LtsP4.SmoothConjectureFor.{u} 4 :=
  rfl

#print axioms LtsP4EqPf.eq
#print axioms LtsP4EqPf.eqDirect
