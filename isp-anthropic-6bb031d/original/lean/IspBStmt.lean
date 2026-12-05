import Statement

/-! IspBStmt (eigen, spoor B, 2026-12-05): alleen een naam voor `¬ Statement.ISP`, zodat KernelAudit en
expscan (die een constante als formulering verwachten) `Solution.not_ISP` kunnen koppelen. Importeert alleen
het `Statement.lean` van Anthropic (dat alleen Mathlib importeert). -/

namespace IspB

def NotISP : Prop := ¬ Statement.ISP

end IspB
