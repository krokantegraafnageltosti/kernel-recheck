/-! RookAx (eigen, spoor B): rooktest van ax_ok onder Lean 4.34.1. Positief: alleen (een deel van) de drie
standaardaxioma's, met universum-achtervoegsel door `pp.universes`; ook "geen axioma's". Negatief: een eigen
axioma. -/
theorem rookAxDrie (p : Prop) : p ∨ ¬p := Classical.em p
theorem rookAxGeen : True := trivial
axiom rookAxVreemd : False
theorem rookAxBad : False := rookAxVreemd
set_option pp.universes true in
#print axioms rookAxDrie
set_option pp.universes true in
#print axioms rookAxGeen
set_option pp.universes true in
#print axioms rookAxBad
