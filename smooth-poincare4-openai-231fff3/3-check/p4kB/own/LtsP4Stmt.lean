import LtsP4

/-! Formulering voor KernelAudit (eigen): de negatie van de kopie in dimensie 4. -/
def LtsP4Stmt.NotSC4.{v} : Prop := ¬ LtsP4.SmoothConjectureFor.{v} 4
