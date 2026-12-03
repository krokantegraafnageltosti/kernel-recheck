/-
NanodaSun (eigen, vertrouwd; Z0 zonnebloem 2026-12-03): koppelt de stelling van openai/math aan de eigen
formulering (alleen Mathlib) en de brug aan de formulering van Left to Solve, zodat nanoda dat zelf typeert.
-/
import KernelAuditChallenge
import LtsChallenge
import SunflowerBridge

namespace NanodaSun

theorem sun.{u} : KernelAuditChallenge.Statement.{u} :=
  OAI.Combinatorics.Sunflower.erdosRadoSunflower.{u}

theorem lts : LtsChallenge.Statement := SunflowerBridge.main

end NanodaSun
