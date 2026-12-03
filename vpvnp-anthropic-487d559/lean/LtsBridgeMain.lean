import LtsBridge
import Solution

/-! De LTS-formulering, met het bewijs van Anthropic (`Solution.separation`) via de brug. -/

theorem LtsBridge.main : OMA.S_wpc_vp_vs_vnp.Statement :=
  LtsBridge.bridge Solution.separation.{0}
