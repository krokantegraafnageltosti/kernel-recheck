import FormalConjectures.ErdosProblems.«535»
import Mathlib

/-!
Erdős 535: formulering, alleen Mathlib. De `open`-regels, het blok met `f` en de typen van
`erdos_535` en `erdos_535.variants.first_open_case` zijn letterlijk overgenomen uit
formal-conjectures 9097e2f90e66d2f6244209cb1c07f7120d17ec53, FormalConjectures/ErdosProblems/535.lean (sha256 cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591).
Hier staan ze als `def Statement : Prop` en `def StatementFirst : Prop`, zonder `sorry`.
-/

open ArithmeticFunction
open Filter Real
open scoped omega Omega

namespace Lts535Copy

/-- `f r N` is the maximum size of a subset `A ⊆ {1,…,N}` such that no `r`-element
subset of `A` has constant pairwise GCD. -/
noncomputable def f (r N : ℕ) : ℕ :=
  sSup {k : ℕ | ∃ A : Finset ℕ, A ⊆ Finset.Icc 1 N ∧
    (∀ S ⊆ A, S.card = r →
      ¬ (∃ d, (S : Set ℕ).Pairwise fun a b => Nat.gcd a b = d)) ∧
    A.card = k}

/-- Type van `Erdos535.erdos_535`. -/
def Statement : Prop := ∀ r ≥ 3, ∃ c > (0 : ℝ),
    ∀ᶠ (N : ℕ) in atTop,
      (f r N : ℝ) ≤ (N : ℝ) ^ (c / log (log (N : ℝ)))

/-- Type van `Erdos535.erdos_535.variants.first_open_case`. -/
def StatementFirst : Prop := ∃ c > (0 : ℝ),
    ∀ᶠ (N : ℕ) in atTop,
      (f 3 N : ℝ) ≤ (N : ℝ) ^ (c / log (log (N : ℝ)))

end Lts535Copy

/-! Gelijkheid van de typen: het echte formal-conjectures-bestand tegen de kopie. -/
theorem eq_main : (type_of% @Erdos535.erdos_535) = Lts535Copy.Statement := rfl
theorem eq_first :
    (type_of% @Erdos535.erdos_535.variants.first_open_case) = Lts535Copy.StatementFirst := rfl
#print axioms eq_main
#print axioms eq_first
#print axioms Erdos535.erdos_535
