import Lts535

/-!
Vervangmodule voor `FormalConjectures.ErdosProblems.«535»`, zodat de reductie
`reductions/Erdos535.erdos_535.R2.lean` ongewijzigd compileert zonder formal-conjectures.
`f` komt uit `Lts535`; de twee stellingen hebben letterlijk het type uit
formal-conjectures 9097e2f90e66d2f6244209cb1c07f7120d17ec53, FormalConjectures/ErdosProblems/535.lean (sha256 cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591),
en zijn net als daar met `sorry` gelaten. De reductie gebruikt alleen hun type (`type_of%`).
-/

open ArithmeticFunction
open Filter Real
open scoped omega Omega

namespace Erdos535

theorem erdos_535 : ∀ r ≥ 3, ∃ c > (0 : ℝ),
    ∀ᶠ (N : ℕ) in atTop,
      (f r N : ℝ) ≤ (N : ℝ) ^ (c / log (log (N : ℝ))) := by
  sorry

theorem erdos_535.variants.first_open_case : ∃ c > (0 : ℝ),
    ∀ᶠ (N : ℕ) in atTop,
      (f 3 N : ℝ) ≤ (N : ℝ) ^ (c / log (log (N : ℝ))) := by
  sorry

end Erdos535
