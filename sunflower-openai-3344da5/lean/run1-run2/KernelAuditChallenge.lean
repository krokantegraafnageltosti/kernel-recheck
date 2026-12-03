import Mathlib

/-!
Vertrouwde formulering voor KernelAudit. Importeert alleen Mathlib.
Letterlijk de uitspraak uit openai/math `lean/ComparatorChallenges/Sunflower.lean`
(zoals in `Audit.lean` van de build), maar als `def` over alle r.
-/

open scoped Classical

universe u

namespace KernelAuditChallenge

def Statement.{v} : Prop :=
  ∀ r : ℕ, 3 ≤ r →
    ∃ C : ℕ, 1 ≤ C ∧ ∀ (k : ℕ) (α : Type v) (F : Finset (Finset α)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
      ∃ G ⊆ F, G.card = r ∧ ∃ K : Finset α,
        ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = K

end KernelAuditChallenge

