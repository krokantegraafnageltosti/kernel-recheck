import OpgStmt

/-! Formulering voor KernelAudit (eigen): de negatie van de opg-formulering (bordvorm `¬ (type_of% @main)`). -/
def LtsOpgStmt.Stmt.{v} : Prop := ¬ (type_of% @OMA.S_opg_smooth_4_dimensional_poincare_conjecture.main.{v})
