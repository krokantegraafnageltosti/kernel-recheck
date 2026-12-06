import OpgN1
import OAI.Yamabe.ExoticSphere

/-!
Brug b (eigen): de negatie van de opg-formulering, rechtstreeks uit `OAI.Yamabe.exotic_four_sphere_exists`
(openai/math 231fff3). De `ULift`-kaarten volgen de constructie in `OAI/Geometry/SmoothPoincare.lean`
van openai/math (Apache 2.0), die daar `local`/`private` is en dus niet hergebruikt kan worden.
-/
open Metric
open scoped Manifold ContDiff ContinuousMap
universe u

namespace LtsOpgTacN1
local notation "E4" => EuclideanSpace ℝ (Fin 4)

variable {M : Type} [TopologicalSpace M] [ChartedSpace E4 M]

/-- Kaarten terugtrekken langs `ULift.down`. -/
noncomputable local instance liftCharted : ChartedSpace E4 (ULift.{u} M) where
  atlas := Homeomorph.ulift.transOpenPartialHomeomorph '' atlas E4 M
  chartAt x := Homeomorph.ulift.transOpenPartialHomeomorph (chartAt E4 x.down)
  mem_chart_source x := mem_chart_source E4 x.down
  chart_mem_atlas x := ⟨_, chart_mem_atlas E4 x.down, rfl⟩

theorem liftIsManifold [IsManifold (𝓡 4) ∞ M] : IsManifold (𝓡 4) ∞ (ULift.{u} M) where
  compatible := by
    rintro _ _ ⟨e, he, rfl⟩ ⟨f, hf, rfl⟩
    change e.symm.trans f ∈ contDiffGroupoid ∞ (𝓡 4)
    exact (contDiffGroupoid ∞ (𝓡 4)).compatible he hf

attribute [local instance] liftIsManifold

/-- `ULift.down` als diffeomorfisme. -/
noncomputable def liftDiffeomorph [IsManifold (𝓡 4) ∞ M] : ULift.{u} M ≃ₘ⟮𝓡 4, 𝓡 4⟯ M where
  toEquiv := Equiv.ulift
  contMDiff_toFun x := by
    refine contMDiffAt_iff.mpr ⟨Homeomorph.ulift.continuous.continuousAt, ?_⟩
    exact (contMDiffAt_iff.mp (contMDiffAt_id (I := 𝓡 4) (n := ∞) (x := x.down))).2
  contMDiff_invFun x := by
    refine contMDiffAt_iff.mpr ⟨Homeomorph.ulift.symm.continuous.continuousAt, ?_⟩
    exact (contMDiffAt_iff.mp (contMDiffAt_id (I := 𝓡 4) (n := ∞) (x := x))).2

/-- Brug b: ¬ (type_of% @main), voor elk universum. -/
theorem disproof : ¬ (type_of% @OMA.S_opg_smooth_4_dimensional_poincare_conjecture_N1.main.{u}) := by
  intro h
  obtain ⟨X, t, c, hm, ⟨e⟩, hd⟩ := OAI.Yamabe.exotic_four_sphere_exists
  let _ : ChartedSpace E4 (ULift.{u} X) := liftCharted
  have : IsManifold (𝓡 4) ∞ (ULift.{u} X) := liftIsManifold
  let f : ULift.{u} X ≃ₘ⟮𝓡 4, 𝓡 4⟯ X := liftDiffeomorph
  let g : ULift.{u} X ≃ₜ sphere (0 : EuclideanSpace ℝ (Fin 5)) 1 := f.toHomeomorph.trans e
  have : T2Space (ULift.{u} X) := g.symm.t2Space
  have : SecondCountableTopology (ULift.{u} X) := g.secondCountableTopology
  obtain ⟨d⟩ := h (ULift.{u} X) ⟨g.toHomotopyEquiv⟩
  exact hd ⟨f.symm.trans d⟩

end LtsOpgTacN1

#print axioms LtsOpgTacN1.disproof
