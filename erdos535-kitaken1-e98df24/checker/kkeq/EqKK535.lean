import FormalConjectures.ErdosProblems.«535»
import Mathlib

/-!
Erdős 535, eigen kopie van de formulering, alleen Mathlib. De `open`-regels, het definitieblok
(`NoConstantPairwiseGcdCoprimeSubsets`, `AllBigOmega`, `f`) en de typen van `erdos_535`,
`erdos_535.variants.first_open_case` en `erdos_535.variants.sunflower_strong` zijn letterlijk
overgenomen uit formal-conjectures 9097e2f90e66d2f6244209cb1c07f7120d17ec53,
FormalConjectures/ErdosProblems/535.lean (sha256 cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591).
Hier in namespace `Lts535K`, met de typen als `def … : Prop`, zonder `sorry`.
-/

open ArithmeticFunction
open Filter Real
open scoped omega Omega

namespace Lts535K

/-- No `r`-subset has constant pairwise GCD with coprime quotients. -/
def NoConstantPairwiseGcdCoprimeSubsets (r : ℕ) (A : Finset ℕ) : Prop :=
  ∀ S ⊆ A, S.card = r →
    ¬ (∃ d, 0 < d ∧ (S : Set ℕ).Pairwise (fun a b => Nat.gcd a b = d) ∧
      ∀ a ∈ S, ∃ b, a = d * b ∧ Nat.gcd b d = 1)

/--
All elements of `A` are positive and have exactly `k` prime factors,
counted with multiplicity.

Erdős [Er73] explains that Abbott pointed out the ordinary sunflower conjecture
does not seem to suffice for Problem 535; the corrected stronger auxiliary
statement uses $Ω$, not $ω$.
-/
def AllBigOmega (k : ℕ) (A : Finset ℕ) : Prop :=
  ∀ a ∈ A, 1 ≤ a ∧ Ω a = k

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

/-- Type van `Erdos535.erdos_535.variants.sunflower_strong`. -/
def StatementStrong : Prop := ∀ {r : ℕ} (hr : 3 ≤ r),
    ∃ c_r > (0 : ℝ),
      ∀ k : ℕ, ∀ A : Finset ℕ,
        AllBigOmega k A →
        NoConstantPairwiseGcdCoprimeSubsets r A →
        (A.card : ℝ) ≤ c_r ^ k

end Lts535K

/-! Typegelijkheid: de echte formal-conjectures-constanten (9097e2f) tegen de eigen kopie `Lts535K`. -/
set_option pp.universes true

theorem eq_strong :
    (type_of% @Erdos535.erdos_535.variants.sunflower_strong) = Lts535K.StatementStrong := rfl
theorem eq_main : (type_of% @Erdos535.erdos_535) = Lts535K.Statement := rfl
theorem eq_first :
    (type_of% @Erdos535.erdos_535.variants.first_open_case) = Lts535K.StatementFirst := rfl
open Lean in
#eval show CoreM Unit from do
  for n in [``Erdos535.erdos_535, ``Erdos535.erdos_535.variants.first_open_case,
            ``Erdos535.erdos_535.variants.sunflower_strong, ``Lts535K.Statement, ``Lts535K.StatementFirst,
            ``Lts535K.StatementStrong, ``eq_strong, ``eq_main, ``eq_first] do
    IO.println s!"levelParams {n}: {(← getConstInfo n).levelParams}"
#check @Erdos535.erdos_535.variants.sunflower_strong
#check @Erdos535.erdos_535
#check @Erdos535.erdos_535.variants.first_open_case
#print axioms eq_strong
#print axioms eq_main
#print axioms eq_first
