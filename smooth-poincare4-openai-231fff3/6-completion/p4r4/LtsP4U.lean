import FormalConjectures.Millennium.Poincare
import LtsP4
import LtsUniv

/-! Stap 1 (eigen): universa van de bordstelling, en de mislukte toets uit de herstelronde letterlijk herhaald. -/
universe u

#lts_univ PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four
#lts_univ PoincareConjecture.SmoothConjectureFor
#lts_univ LtsP4.SmoothConjectureFor

set_option pp.universes true in
theorem LtsP4U.eqDirect :
    (type_of% @PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four) = LtsP4.SmoothConjectureFor.{u} 4 :=
  rfl

#lts_univ LtsP4U.eqDirect
