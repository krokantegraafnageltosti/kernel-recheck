import OAI.Combinatorics.Sunflower.FixedBase

open scoped Classical

universe u

/-- De stelling letterlijk zoals in ComparatorChallenges/Sunflower.lean,
bewezen met OpenAI's bewijs: controleert dat de uitspraak is wat we lazen. -/
theorem sunflowerStatementCheck (r : ℕ) (hr : 3 ≤ r) :
    ∃ C : ℕ, 1 ≤ C ∧ ∀ (k : ℕ) (α : Type u) (F : Finset (Finset α)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
      ∃ G ⊆ F, G.card = r ∧ ∃ K : Finset α,
        ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = K :=
  OAI.Combinatorics.Sunflower.erdosRadoSunflower r hr

#check @OAI.Combinatorics.Sunflower.erdosRadoSunflower
#print axioms OAI.Combinatorics.Sunflower.erdosRadoSunflower
#print axioms sunflowerStatementCheck
