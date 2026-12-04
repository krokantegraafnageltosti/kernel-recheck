import Mathlib
import OAI.Combinatorics.Sunflower.FixedBase
import Lts535
import OMAReductions.R_Erdos535_erdos_535_R2
import OMAProofs.Erdos535_R2_H2

/-!
Brug: `erdosRadoSunflower` (openai/math 3344da5) → `Erdos535.Statement` en `Erdos535.StatementFirst`
(Lts535: letterlijk de typen van `Erdos535.erdos_535` en `…variants.first_open_case`,
formal-conjectures 9097e2f), via de reductie `reductions/Erdos535.erdos_535.R2.lean` en het bewijs
`proofs/Erdos535.erdos_535.R2.H2.lean` van Left to Solve (beide ongewijzigd).
H1 van de reductie is `erdosRadoSunflower.{0}` met α = ℕ; alleen de `DecidableEq`-instantie
van `∩` verschilt (OAI werkt met `open scoped Classical`), vandaar `convert`.
-/

namespace Bridge535

open OMA.R_Erdos535_erdos_535_R2

theorem h1 : H1 := by
  intro r hr
  obtain ⟨C, hC, h⟩ := OAI.Combinatorics.Sunflower.erdosRadoSunflower.{0} r hr
  refine ⟨C, hC, fun k F hF hlt => ?_⟩
  obtain ⟨G, hGF, hGr, K, hK⟩ := h k ℕ F hF hlt
  exact ⟨G, hGF, hGr, K, fun A hA B hB hAB => by convert hK A hA B hB hAB⟩

theorem main : Erdos535.Statement :=
  OMA.R_Erdos535_erdos_535_R2.main h1 OMA.solution

theorem first_open_case : Erdos535.StatementFirst :=
  main 3 le_rfl

end Bridge535

#print axioms Bridge535.main
#print axioms Bridge535.first_open_case
