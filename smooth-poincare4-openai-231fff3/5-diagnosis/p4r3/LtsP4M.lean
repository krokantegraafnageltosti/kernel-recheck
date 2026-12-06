module

public import FormalConjecturesUtil

/-! Stap 4 (eigen): dezelfde kopie, met precies de kop, imports en `open scoped`-regel van
FormalConjectures/Millennium/Poincare.lean (9097e2f); `ℝ^` komt hier uit de scoped notatie. -/

@[expose] public section

universe u

namespace LtsP4M

open scoped Manifold ContDiff EuclideanGeometry ContinuousMap

local macro:max "𝕊" noWs n:superscript(term) : term =>
  `(Metric.sphere (0 : EuclideanSpace ℝ (Fin ($(⟨n.raw[0]⟩) + 1))) 1)

def SmoothConjectureFor (n : ℕ) : Prop :=
  ∀ (M : Type u) [TopologicalSpace M] [T2Space M] [ChartedSpace (ℝ^n) M]
    [IsManifold (𝓡 n) ∞ M], M ≃ₕ 𝕊ⁿ → Nonempty (M ≃ₘ⟮𝓡 n, 𝓡 n⟯ 𝕊ⁿ)

end LtsP4M
