/-
NanodaE535 (eigen, vertrouwd; 2026-12-03): koppelt de brug aan de eigen formulering (Lts535, alleen Mathlib;
typen letterlijk uit formal-conjectures 9097e2f), zodat nanoda zelf typeert dat Bridge535.main een bewijs van
Erdos535.Statement is en Bridge535.first_open_case een bewijs van Erdos535.StatementFirst.
-/
import Lts535
import Bridge535

namespace NanodaE535

theorem main : Erdos535.Statement := Bridge535.main

theorem first : Erdos535.StatementFirst := Bridge535.first_open_case

end NanodaE535
