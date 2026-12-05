import Mathlib

/-! RookStyle (eigen, spoor B): precies één soort waarschuwing, van een stijllinter
(lange regel). De stijlcontrole moet die alleen tellen en doorlaten. -/

set_option linter.style.longLine true

theorem rookStyleLangeRegel : (1 : Nat) + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 = 16 := rfl
