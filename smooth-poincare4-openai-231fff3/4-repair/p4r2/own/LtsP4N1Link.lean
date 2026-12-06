import LtsP4N1
import OAI.Geometry.SmoothPoincare

/-! Negatieve controle N1, bouwerkant (eigen): deze koppeling moet falen (r. 7). -/
universe u

theorem LtsP4N1Link.link : ¬ LtsP4N1.Stmt.{u} := OAI.Geometry.SmoothPoincare.smooth_dimension_four_false.{u}
