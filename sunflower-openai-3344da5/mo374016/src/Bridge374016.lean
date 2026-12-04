import Mathlib
import OAI.Combinatorics.Sunflower.FixedBase

/-!
Brug van `OAI.Combinatorics.Sunflower.erdosRadoSunflower` (openai/math 3344da5) naar
`main` van statements/mo-374016.lean (lefttosolve2/open-math-agents). `Diverse` en het
type van `main` zijn letterlijk overgenomen; KernelAudit vergelijkt het type via de
kernel met `Lts374016.Statement`, dat alleen Mathlib importeert.

Idee: een r-zonnebloem met r ≥ 3 is nooit divers. Diversiteit vraagt een punt in precies
2 leden; zo'n punt ligt in de kern en dus in alle r ≥ 3 leden. Een r-diverse familie
heeft dus geen r-zonnebloem, en dan geeft erdosRadoSunflower |F| ≤ C^k.
-/

namespace Bridge374016

/-- The family `G` is diverse: for every `1 ≤ i ≤ r` some point lies in exactly `i` members. -/
def Diverse (r : ℕ) (G : Finset (Finset ℕ)) : Prop :=
  ∀ i, 1 ≤ i → i ≤ r → ∃ x : ℕ, (G.filter fun A => x ∈ A).card = i

/-- Een r-zonnebloem met r ≥ 3 is niet divers: geen punt ligt in precies 2 leden. -/
theorem not_diverse_of_sunflower {r : ℕ} (hr : 3 ≤ r) {G : Finset (Finset ℕ)}
    (hG : G.card = r) {K : Finset ℕ}
    (hK : ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = K) : ¬ Diverse r G := by
  intro hD
  obtain ⟨x, hx⟩ := hD 2 (by norm_num) (by omega)
  obtain ⟨A, B, hAB, hfilt⟩ := Finset.card_eq_two.mp hx
  have hA : A ∈ G.filter (fun A => x ∈ A) := by rw [hfilt]; simp
  have hB : B ∈ G.filter (fun A => x ∈ A) := by rw [hfilt]; simp
  rw [Finset.mem_filter] at hA hB
  have hxK : x ∈ K := by
    rw [← hK A hA.1 B hB.1 hAB]; exact Finset.mem_inter.mpr ⟨hA.2, hB.2⟩
  have hall : G.filter (fun A => x ∈ A) = G := by
    apply Finset.filter_true_of_mem
    intro D hD
    by_cases hDA : D = A
    · exact hDA ▸ hA.2
    · have := hK D hD A hA.1 hDA
      exact (Finset.mem_inter.mp (this ▸ hxK)).1
  rw [hall, hG] at hx
  omega

theorem main : ∀ r : ℕ, 3 ≤ r → ∃ C : ℕ, ∀ k : ℕ, ∀ F : Finset (Finset ℕ),
    (∀ A ∈ F, A.card = k) → (∀ G ⊆ F, G.card = r → Diverse r G) → F.card ≤ C ^ k := by
  intro r hr
  obtain ⟨C, -, hC⟩ := OAI.Combinatorics.Sunflower.erdosRadoSunflower.{0} r hr
  refine ⟨C, fun k F hF hdiv => ?_⟩
  by_contra hlt
  obtain ⟨G, hGF, hGr, K, hK⟩ := hC k ℕ F hF (not_le.mp hlt)
  refine not_diverse_of_sunflower hr hGr (K := K) (fun A hA B hB hAB => ?_) (hdiv G hGF hGr)
  convert hK A hA B hB hAB

end Bridge374016

#print axioms Bridge374016.main
