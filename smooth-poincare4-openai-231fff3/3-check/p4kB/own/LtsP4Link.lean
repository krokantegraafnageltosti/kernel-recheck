import LtsP4Stmt
import OAI.Geometry.SmoothPoincare

/-! Brug a, bouwerkant (eigen): de stelling van openai/math is een bewijs van de negatie van de kopie. -/
universe u

theorem LtsP4Link.link : LtsP4Stmt.NotSC4.{u} := OAI.Geometry.SmoothPoincare.smooth_dimension_four_false.{u}

theorem LtsP4Link.linkDirect : ¬ LtsP4.SmoothConjectureFor.{u} 4 :=
  OAI.Geometry.SmoothPoincare.smooth_dimension_four_false.{u}

#print axioms LtsP4Link.link
#print axioms LtsP4Link.linkDirect
