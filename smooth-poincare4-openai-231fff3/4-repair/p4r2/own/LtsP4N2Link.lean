import LtsP4N2
import OAI.Geometry.SmoothPoincare

/-! Negatieve controle N2, bouwerkant (eigen): deze koppeling moet falen (r. 7). -/
universe u

theorem LtsP4N2Link.link : ¬ LtsP4N2.Stmt.{u} := OAI.Geometry.SmoothPoincare.smooth_dimension_four_false.{u}
