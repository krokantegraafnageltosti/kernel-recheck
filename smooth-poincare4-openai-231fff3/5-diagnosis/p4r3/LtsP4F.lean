import FormalConjecturesUtil

/-! Stap 4, extra (eigen): als LtsP4M (zelfde import en `open scoped`-regel als Poincare.lean),
maar geen `module`-bestand: gewone `import FormalConjecturesUtil`. -/

universe u

namespace LtsP4F

open scoped Manifold ContDiff EuclideanGeometry ContinuousMap

local macro:max "𝕊" noWs n:superscript(term) : term =>
  `(Metric.sphere (0 : EuclideanSpace ℝ (Fin ($(⟨n.raw[0]⟩) + 1))) 1)

def SmoothConjectureFor (n : ℕ) : Prop :=
  ∀ (M : Type u) [TopologicalSpace M] [T2Space M] [ChartedSpace (ℝ^n) M]
    [IsManifold (𝓡 n) ∞ M], M ≃ₕ 𝕊ⁿ → Nonempty (M ≃ₘ⟮𝓡 n, 𝓡 n⟯ 𝕊ⁿ)

end LtsP4F
