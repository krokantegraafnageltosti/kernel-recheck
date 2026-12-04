import Lts374016
import Bridge374016
import Stmt374016

/-!
Koppelmodule voor nanoda (n374016). `Lts374016` is de eigen formulering (alleen Mathlib),
`Bridge374016` de brug vanuit `erdosRadoSunflower` (openai/math 3344da5), en `Stmt374016` het echte
`statements/mo-374016.lean` van lefttosolve2/open-math-agents (upstream/main 0f5492f2c7, sha256
34c46d518a78d87ffd2e79c956bcf3741cbc62d5a03141f0b34714808e0dbc4b), ongewijzigd, alleen anders genoemd.
`type_of%` neemt het type van `OMA.S_mo_374016.main`, niet het bewijs (`sorry`).
-/

namespace NanodaM374016
theorem main : Lts374016.Statement := Bridge374016.main
theorem real : type_of% @OMA.S_mo_374016.main := Bridge374016.main
end NanodaM374016
