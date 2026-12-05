import IspBStmt
import Solution

/-! IspBLink (eigen, spoor B, 2026-12-05): koppelt elke hoofdstelling van `Solution.lean` aan zijn formulering
uit `Statement.lean` (Anthropic, alleen Mathlib). -/

namespace IspBLink

theorem onL2 : Statement.OnL2 := Solution.onL2

theorem notISP : IspB.NotISP := Solution.not_ISP

theorem hsf : Statement.HilbertSpaceForm := Solution.hilbert_space_form

end IspBLink

set_option pp.universes true in
#print axioms IspBLink.onL2
set_option pp.universes true in
#print axioms IspBLink.notISP
set_option pp.universes true in
#print axioms IspBLink.hsf
