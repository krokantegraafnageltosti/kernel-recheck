import LtsOpgLink
import OpgN1

/-! Negatieve controle opg-N1 (eigen): directe koppeling van het bewezen LtsOpgLink.disproof; moet falen (r. 7). -/
universe u

theorem LtsOpgN1Link.link : ¬ (type_of% @OMA.S_opg_smooth_4_dimensional_poincare_conjecture_N1.main.{u}) := LtsOpgLink.disproof.{u}
