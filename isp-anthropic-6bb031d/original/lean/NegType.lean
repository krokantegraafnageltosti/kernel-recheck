import Statement

/-! NegType (eigen, spoor B): negatieve controle voor TypeEq. Dezelfde namen als in Challenge.lean, maar met
licht gewijzigde typen; de typevergelijking in het script moet dit afkeuren. -/

namespace Solution

theorem onL2 : Statement.OnL2 ∨ False := sorry

theorem not_ISP : Statement.ISP → False := sorry

theorem hilbert_space_form : Statement.HilbertSpaceForm ∧ True := sorry

end Solution
