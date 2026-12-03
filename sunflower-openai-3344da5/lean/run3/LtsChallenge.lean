import Mathlib

/-!
Vertrouwde formulering voor KernelAudit (run 3). Importeert alleen Mathlib.
Het type van `OMA.S_wp_sunflower_conjecture.main` uit
`statements/wp-sunflower-conjecture.lean` van lefttosolve2/open-math-agents
(upstream/main d22ee5fc2210e01bc75e46df48a8c49e60950a4c, laatst gewijzigd in
0733c3527f3d65c19269f443a0987b6972482c3b; sha256 van het bestand
9ab1dc8f8cb992b62042d78d2a66a72cc03bc0a80da77a2909885a040eed9227),
letterlijk overgenomen, als `def` in plaats van `theorem ... := by sorry`.
Zoals in het origineel: geen `open scoped Classical`.
-/

namespace LtsChallenge

def Statement : Prop :=
    ∀ r : ℕ, 2 < r → ∃ C : ℕ, ∀ k n : ℕ, ∀ F : Finset (Finset (Fin n)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
        ∃ G : Finset (Finset (Fin n)), G ⊆ F ∧ G.card = r ∧
          ∃ Y : Finset (Fin n), ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = Y

end LtsChallenge
