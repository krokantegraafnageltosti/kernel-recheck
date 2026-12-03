import OAI.Combinatorics.Sunflower.FixedBase

/-!
Brug (run 3): hetzelfde bewijs als `Bridge.lean` uit stap 9 van de build
(sha256 ba475716…), nu als module `SunflowerBridge`, zodat KernelAudit hem kan
importeren. Het type is letterlijk dat van `main` in
statements/wp-sunflower-conjecture.lean; KernelAudit vergelijkt het via de kernel
met `LtsChallenge.Statement`, dat alleen Mathlib importeert.
-/

namespace SunflowerBridge

theorem main :
    ∀ r : ℕ, 2 < r → ∃ C : ℕ, ∀ k n : ℕ, ∀ F : Finset (Finset (Fin n)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
        ∃ G : Finset (Finset (Fin n)), G ⊆ F ∧ G.card = r ∧
          ∃ Y : Finset (Fin n), ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = Y := by
  intro r hr
  obtain ⟨C, -, hC⟩ := OAI.Combinatorics.Sunflower.erdosRadoSunflower.{0} r hr
  refine ⟨C, fun k n F hF hcard => ?_⟩
  obtain ⟨G, hGF, hGr, K, hK⟩ := hC k (Fin n) F hF hcard
  refine ⟨G, hGF, hGr, K, fun A hA B hB hAB => ?_⟩
  convert hK A hA B hB hAB

end SunflowerBridge

#print axioms SunflowerBridge.main
