import Mathlib
import Stmt374016

/-! mo374eq: gelijkheid van het type van `OMA.S_mo_374016.main` (echt statements/mo-374016.lean,
    upstream/main 0f5492f2c7, sha256 34c46d51…dc4b) met een kopie van Lts374016 (alleen Mathlib).
    Hieronder Lts374016.lean zonder de importregel; alleen de naamruimte heet Lts374016Copy. -/

/-!
Vertrouwde formulering voor KernelAudit (mo-374016). Importeert alleen Mathlib.
Bevat `Diverse` en het type van `OMA.S_mo_374016.main` uit `statements/mo-374016.lean`
van lefttosolve2/open-math-agents (upstream/main b088ed3f0300edd97d2e7d4379af99f0ba28bdf1,
laatst gewijzigd in 4a3d0d0ed7594320c7c212c1099a85336542b8d9; sha256 van het bestand
34c46d518a78d87ffd2e79c956bcf3741cbc62d5a03141f0b34714808e0dbc4b), letterlijk
overgenomen; `main` is hier een `def Statement : Prop` in plaats van `theorem ... := by sorry`.
Zoals in het origineel: geen `open scoped Classical`.
-/

namespace Lts374016Copy

/-- The family `G` is diverse: for every `1 ≤ i ≤ r` some point lies in exactly `i` members. -/
def Diverse (r : ℕ) (G : Finset (Finset ℕ)) : Prop :=
  ∀ i, 1 ≤ i → i ≤ r → ∃ x : ℕ, (G.filter fun A => x ∈ A).card = i

def Statement : Prop := ∀ r : ℕ, 2 ≤ r → ∃ C : ℕ, ∀ k : ℕ, ∀ F : Finset (Finset ℕ),
    (∀ A ∈ F, A.card = k) → (∀ G ⊆ F, G.card = r → Diverse r G) → F.card ≤ C ^ k

end Lts374016Copy

theorem eq_main : (type_of% @OMA.S_mo_374016.main) = Lts374016Copy.Statement := rfl

#print axioms eq_main
#print axioms OMA.S_mo_374016.main
