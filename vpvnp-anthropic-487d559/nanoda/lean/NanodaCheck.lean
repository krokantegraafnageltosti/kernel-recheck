/-
NanodaCheck: koppelt de zes stellingen opnieuw aan hun formuleringen, zodat nanoda ze zelf typeert.
Eigen, vertrouwde module (kchk-hoofdstap 2026-12-03). Formuleringen:
  OMA.S_wpc_vp_vs_vnp.Statement  uit LtsChallenge (eigen, vertrouwd)
  Statement.*                    uit Statement (Anthropic; maatstaf voor hun eigen stellingen)
  PermChallenge.PermanentOverReal uit PermChallenge (eigen kopie)
-/
import LtsChallenge
import LtsBridgeMain
import Statement
import Solution
import PermChallenge

namespace NanodaCheck
universe u

theorem lts : OMA.S_wpc_vp_vs_vnp.Statement := LtsBridge.main
theorem sep : Statement.Separation.{u} := Solution.separation.{u}
theorem sepClosure : Statement.SeparationClosure.{u} := Solution.separationClosure.{u}
theorem main : Statement.MainTheorem.{u} := Solution.mainTheorem.{u}
theorem mainApprox : Statement.MainTheoremApprox.{u} := Solution.mainTheoremApprox.{u}
theorem perm : PermChallenge.PermanentOverReal := Solution.permanent_over_real

end NanodaCheck
