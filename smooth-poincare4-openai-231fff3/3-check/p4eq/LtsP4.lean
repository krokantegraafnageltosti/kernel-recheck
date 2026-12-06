import Mathlib

/-! Kopie (eigen bestand, alleen Mathlib) van het definitieblok `SmoothConjectureFor` uit formal-conjectures
9097e2f, FormalConjectures/Millennium/Poincare.lean r. 81-83 (bestand sha256 19215b7e…337d), met de notaties
`ℝ^` (scoped EuclideanGeometry, daar) en `𝕊` (local macro, daar) lokaal nagebouwd. -/

universe u

namespace LtsP4

open scoped Manifold ContDiff ContinuousMap

local notation "ℝ^" n:65 => EuclideanSpace ℝ (Fin n)

local macro:max "𝕊" noWs n:superscript(term) : term =>
  `(Metric.sphere (0 : EuclideanSpace ℝ (Fin ($(⟨n.raw[0]⟩) + 1))) 1)

def SmoothConjectureFor (n : ℕ) : Prop :=
  ∀ (M : Type u) [TopologicalSpace M] [T2Space M] [ChartedSpace (ℝ^n) M]
    [IsManifold (𝓡 n) ∞ M], M ≃ₕ 𝕊ⁿ → Nonempty (M ≃ₘ⟮𝓡 n, 𝓡 n⟯ 𝕊ⁿ)

end LtsP4
