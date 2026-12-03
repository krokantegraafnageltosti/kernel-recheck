import Mathlib

/-!
Formulering van `Solution.permanent_over_real` (anthropics/formal-math, vp-vnp @ 487d559) in een
bestand dat alleen Mathlib importeert. `Computes`, `perm` en `Beyond` zijn letterlijk overgenomen uit
`Statement.lean` van dezelfde commit; het type van de stelling uit `Solution.lean`. Eigen namespace,
zodat KernelAudit controleert dat de kernel beide definities als gelijk ziet.
-/

open MvPolynomial

universe u

namespace PermChallenge

def Computes {R : Type u} {V : Type} [CommSemiring R] (f : MvPolynomial V R) (s : ℕ) : Prop :=
  ∃ l : ℕ → MvPolynomial V R,
    (∀ k < s, (∃ v : V, l k = X v) ∨ (∃ a : R, l k = C a) ∨
      (∃ i < k, ∃ j < k, l k = l i + l j) ∨ (∃ i < k, ∃ j < k, l k = l i * l j)) ∧
    ∃ k < s, l k = f

noncomputable def perm (F : Type u) [CommSemiring F] (m : ℕ) : MvPolynomial (Fin m × Fin m) F :=
  ∑ σ : Equiv.Perm (Fin m), ∏ i, X (σ i, i)

def Beyond (c : ℝ) (m s : ℕ) : Prop := (m : ℝ) ^ (c * Real.logb 2 m ^ (1 / 3 : ℝ)) < s

def PermanentOverReal : Prop :=
  ∃ c : ℝ, 0 < c ∧ ∃ m₀ : ℕ, ∀ m ≥ m₀, ∀ s : ℕ, Computes (perm ℝ m) s → Beyond c m s

end PermChallenge
