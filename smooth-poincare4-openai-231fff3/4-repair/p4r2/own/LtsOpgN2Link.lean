import LtsOpgLink
import OpgN2

/-! Negatieve controle opg-N2 (eigen): directe koppeling van het bewezen LtsOpgLink.disproof; moet falen (r. 7). -/
universe u

theorem LtsOpgN2Link.link : ¬ (type_of% @OMA.S_opg_smooth_4_dimensional_poincare_conjecture_N2.main.{u}) := LtsOpgLink.disproof.{u}
