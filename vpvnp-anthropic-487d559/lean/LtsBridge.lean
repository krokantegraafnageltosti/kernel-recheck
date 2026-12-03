import Statement
import LtsChallenge

/-!
# Brug: Anthropic `Statement.Separation` ⇒ Left to Solve `wpc-vp-vs-vnp`

Eigen bestand. Importeert van Anthropic alleen `Statement` (dat zelf alleen Mathlib
importeert), niet hun bewijs.

Geen `open OMA.S_wpc_vp_vs_vnp`: daar heet de formulering `Statement`, en dat botst met de
namespace `Statement` van Anthropic.
-/
open MvPolynomial

namespace LtsBridge

/-- `n ^ a + a` beheerst een functie die vanaf `N` door `A * n ^ d` begrensd is, voor elke
voldoend grote `a`. -/
lemma self_le_pow {n : ℕ} (hn : 2 ≤ n) (A : ℕ) : A ≤ n ^ A := by
  induction A with
  | zero => simp
  | succ A ih =>
    rw [pow_succ]
    have : 1 ≤ n ^ A := Nat.one_le_pow _ _ (by omega)
    nlinarith

lemma pb_of_le' {f : ℕ → ℕ} {a : ℕ} (h : ∀ n, f n ≤ n ^ a + a) :
    ∃ A d N : ℕ, ∀ n ≥ N, f n ≤ A * n ^ d := by
  refine ⟨a + 1, a, 1, fun n hn => ?_⟩
  have h1 : 1 ≤ n ^ a := Nat.one_le_pow _ _ (by omega)
  have := h n
  nlinarith

lemma le_of_pb' {f : ℕ → ℕ} (h : ∃ A d N : ℕ, ∀ n ≥ N, f n ≤ A * n ^ d) :
    ∃ a₀, ∀ a ≥ a₀, ∀ n, f n ≤ n ^ a + a := by
  obtain ⟨A, d, N, h⟩ := h
  refine ⟨A + d + ∑ k ∈ Finset.range N, f k, fun a ha n => ?_⟩
  by_cases hN : n < N
  · have : f n ≤ ∑ k ∈ Finset.range N, f k :=
      Finset.single_le_sum (f := f) (fun _ _ => Nat.zero_le _) (Finset.mem_range.mpr hN)
    omega
  · have hf := h n (by omega)
    rcases Nat.lt_or_ge n 2 with hn | hn
    · have h0 := Nat.zero_le (n ^ a)
      interval_cases n
      · rcases Nat.eq_zero_or_pos d with rfl | hd
        · simp at hf; omega
        · simp [zero_pow hd.ne'] at hf; omega
      · simp at hf; simp; omega
    · have h1 : A * n ^ d ≤ n ^ A * n ^ d := Nat.mul_le_mul_right _ (self_le_pow hn A)
      have h2 : n ^ (A + d) ≤ n ^ a := Nat.pow_le_pow_right (by omega) (by omega)
      rw [← pow_add] at h1
      omega

lemma pb_affine' {s : ℕ → ℕ} (h : ∃ A d N : ℕ, ∀ n ≥ N, s n ≤ A * n ^ d) (c : ℕ) :
    ∃ A d N : ℕ, ∀ n ≥ N, c * s n + 1 ≤ A * n ^ d := by
  obtain ⟨A, d, N, h⟩ := h
  refine ⟨c * A + 1, d, N + 1, fun n hn => ?_⟩
  have h1 : 1 ≤ n ^ d := Nat.one_le_pow _ _ (by omega)
  have := h n (by omega)
  have : c * s n ≤ c * (A * n ^ d) := Nat.mul_le_mul_left _ this
  nlinarith

lemma totalDegree_aeval_le {V W : Type} {F : Type} [CommSemiring F]
    (φ : W → MvPolynomial V F) (hφ : ∀ i, (φ i).totalDegree ≤ 1) (g : MvPolynomial W F) :
    (aeval φ g).totalDegree ≤ g.totalDegree := by
  conv_lhs => rw [g.as_sum, map_sum]
  refine (totalDegree_finsetSum _ _).trans (Finset.sup_le fun v hv => ?_)
  rw [aeval_monomial]
  refine (totalDegree_mul _ _).trans ?_
  rw [algebraMap_eq, totalDegree_C, zero_add]
  refine (totalDegree_finsetProd _ _).trans ?_
  refine le_trans ?_ (le_totalDegree hv)
  refine Finset.sum_le_sum fun i _ => ?_
  refine (totalDegree_pow _ _).trans ?_
  simpa using Nat.mul_le_mul_left (v i) (hφ i)

lemma totalDegree_sum_aeval_le {V : Type} {F : Type} [Field F] {r : ℕ}
    (g : MvPolynomial (V ⊕ Fin r) F) :
    (∑ e : Fin r → Bool,
        aeval (Sum.elim X fun i => if e i then (1 : MvPolynomial V F) else 0) g).totalDegree
      ≤ g.totalDegree := by
  refine (totalDegree_finsetSum _ _).trans (Finset.sup_le fun e _ => ?_)
  refine totalDegree_aeval_le _ (fun i => ?_) g
  cases i with
  | inl v => simp [totalDegree_X]
  | inr i => by_cases h : e i <;> simp [h]


/-! ## Circuits als lijst (nieuwste poort vooraan) -/

section Lists
variable {V F : Type} [CommSemiring F]

/-- `x` mag na de lijst `L` komen: een variabele, een constante, of een som of product van
twee elementen van `L`. -/
def Ok (L : List (MvPolynomial V F)) (x : MvPolynomial V F) : Prop :=
  (∃ v, x = X v) ∨ (∃ c, x = C c) ∨ (∃ y ∈ L, ∃ z ∈ L, x = y + z) ∨ (∃ y ∈ L, ∃ z ∈ L, x = y * z)

inductive Valid : List (MvPolynomial V F) → Prop
  | nil : Valid []
  | cons {L : List (MvPolynomial V F)} {x : MvPolynomial V F} : Valid L → Ok L x → Valid (x :: L)

/-- Een geldige lijst als genummerde poorten (`l k = 0` voorbij de lengte). -/
lemma valid_index {L : List (MvPolynomial V F)} (hL : Valid L) :
    ∃ l : ℕ → MvPolynomial V F, (∀ k, L.length ≤ k → l k = 0) ∧
      (∀ k < L.length, (∃ v : V, l k = X v) ∨ (∃ a : F, l k = C a) ∨
        (∃ i < k, ∃ j < k, l k = l i + l j) ∨ (∃ i < k, ∃ j < k, l k = l i * l j)) ∧
      ∀ y ∈ L, ∃ k < L.length, l k = y := by
  induction hL with
  | nil => exact ⟨fun _ => 0, fun _ _ => rfl, fun k hk => absurd hk (by simp), fun y hy => by simp at hy⟩
  | @cons L x _ hx ih =>
    obtain ⟨l, h0, hok, hmem⟩ := ih
    refine ⟨fun k => if k = L.length then x else l k, ?_, ?_, ?_⟩
    · intro k hk
      simp only [List.length_cons] at hk
      dsimp only
      rw [if_neg (by omega)]; exact h0 k (by omega)
    · intro k hk
      simp only [List.length_cons] at hk
      dsimp only
      have hl : ∀ i < L.length, (if i = L.length then x else l i) = l i :=
        fun i hi => if_neg (by omega)
      by_cases hkn : k = L.length
      · subst hkn
        rw [if_pos rfl]
        rcases hx with ⟨v, rfl⟩ | ⟨c, rfl⟩ | ⟨y, hy, z, hz, rfl⟩ | ⟨y, hy, z, hz, rfl⟩
        · exact Or.inl ⟨v, rfl⟩
        · exact Or.inr (Or.inl ⟨c, rfl⟩)
        · obtain ⟨i, hi, rfl⟩ := hmem y hy
          obtain ⟨j, hj, rfl⟩ := hmem z hz
          exact Or.inr (Or.inr (Or.inl ⟨i, hi, j, hj, by rw [hl i hi, hl j hj]⟩))
        · obtain ⟨i, hi, rfl⟩ := hmem y hy
          obtain ⟨j, hj, rfl⟩ := hmem z hz
          exact Or.inr (Or.inr (Or.inr ⟨i, hi, j, hj, by rw [hl i hi, hl j hj]⟩))
      · have hk' : k < L.length := by omega
        rw [hl k hk']
        rcases hok k hk' with h | h | ⟨i, hi, j, hj, e⟩ | ⟨i, hi, j, hj, e⟩
        · exact Or.inl h
        · exact Or.inr (Or.inl h)
        · exact Or.inr (Or.inr (Or.inl ⟨i, hi, j, hj, by rw [hl i (by omega), hl j (by omega), e]⟩))
        · exact Or.inr (Or.inr (Or.inr ⟨i, hi, j, hj, by rw [hl i (by omega), hl j (by omega), e]⟩))
    · intro y hy
      dsimp only
      rcases List.mem_cons.mp hy with rfl | hy
      · exact ⟨L.length, by simp, if_pos rfl⟩
      · obtain ⟨k, hk, rfl⟩ := hmem y hy
        exact ⟨k, by simp; omega, if_neg (by omega)⟩

/-- Een element dat een variabele of constante is, of al in de lijst staat, kan erbij. -/
lemma ensure {L : List (MvPolynomial V F)} {x : MvPolynomial V F} (hL : Valid L)
    (hx : (∃ v, x = X v) ∨ (∃ c, x = C c) ∨ x ∈ L) :
    ∃ L', Valid L' ∧ L'.length ≤ L.length + 1 ∧ x ∈ L' ∧ ∀ y ∈ L, y ∈ L' := by
  rcases hx with h | h | h
  · exact ⟨x :: L, hL.cons (Or.inl h), by simp, by simp, fun y hy => List.mem_cons_of_mem _ hy⟩
  · exact ⟨x :: L, hL.cons (Or.inr (Or.inl h)), by simp, by simp,
      fun y hy => List.mem_cons_of_mem _ hy⟩
  · exact ⟨L, hL, by omega, h, fun _ h => h⟩

end Lists

/-- Eén LTS-poort (`+`, `-` of `*`) kost hooguit vijf plaatsen; aftrekken gaat via `C (-1)`. -/
lemma gate {V F : Type} [CommRing F] {L : List (MvPolynomial V F)} {a b w : MvPolynomial V F}
    (hL : Valid L) (ha : (∃ v, a = X v) ∨ (∃ c, a = C c) ∨ a ∈ L)
    (hb : (∃ v, b = X v) ∨ (∃ c, b = C c) ∨ b ∈ L) (hw : w = a + b ∨ w = a - b ∨ w = a * b) :
    ∃ L', Valid L' ∧ L'.length ≤ L.length + 5 ∧ w ∈ L' ∧ ∀ y ∈ L, y ∈ L' := by
  obtain ⟨L1, hL1, hlen1, ha1, hs1⟩ := ensure hL ha
  have hb' : (∃ v, b = X v) ∨ (∃ c, b = C c) ∨ b ∈ L1 := by
    rcases hb with h | h | h
    · exact Or.inl h
    · exact Or.inr (Or.inl h)
    · exact Or.inr (Or.inr (hs1 _ h))
  obtain ⟨L2, hL2, hlen2, hb2, hs2⟩ := ensure hL1 hb'
  have ha2 := hs2 _ ha1
  rcases hw with hw | hw | hw
  · refine ⟨w :: L2, hL2.cons (Or.inr (Or.inr (Or.inl ⟨a, ha2, b, hb2, hw⟩))), by simp; omega,
      by simp, fun y hy => List.mem_cons_of_mem _ (hs2 _ (hs1 _ hy))⟩
  · -- a - b = a + C (-1) * b
    have hL3 : Valid (C (-1) :: L2) := hL2.cons (Or.inr (Or.inl ⟨-1, rfl⟩))
    have hL4 : Valid ((C (-1) * b) :: C (-1) :: L2) :=
      hL3.cons (Or.inr (Or.inr (Or.inr ⟨C (-1), by simp, b, by simp [hb2], rfl⟩)))
    have hL5 : Valid (w :: (C (-1) * b) :: C (-1) :: L2) :=
      hL4.cons (Or.inr (Or.inr (Or.inl ⟨a, by simp [ha2], C (-1) * b, by simp,
        by rw [hw, map_neg, map_one]; ring⟩)))
    refine ⟨_, hL5, by simp; omega, by simp, fun y hy => by simp [hs2 _ (hs1 _ hy)]⟩
  · refine ⟨w :: L2, hL2.cons (Or.inr (Or.inr (Or.inr ⟨a, ha2, b, hb2, hw⟩))), by simp; omega,
      by simp, fun y hy => List.mem_cons_of_mem _ (hs2 _ (hs1 _ hy))⟩


/-! ## Grenzen in de vorm van de LTS-formulering -/

lemma pb_of_le {f : ℕ → ℕ} {a : ℕ} (h : ∀ n, f n ≤ n ^ a + a) :
    OMA.S_wpc_vp_vs_vnp.PolynomiallyBounded f := pb_of_le' h

/-! ## Circuits -/

lemma computes_of_valid {V F : Type} [Field F] {L : List (MvPolynomial V F)}
    {f : MvPolynomial V F} {t : ℕ} (hL : Valid L) (hf : f ∈ L) (ht : L.length ≤ t) :
    Statement.Computes f t := by
  obtain ⟨l, h0, hok, hmem⟩ := valid_index hL
  refine ⟨l, fun k hk => ?_, ?_⟩
  · by_cases hkL : k < L.length
    · exact hok k hkL
    · exact Or.inr (Or.inl ⟨0, by rw [h0 k (by omega), map_zero]⟩)
  · obtain ⟨k, hk, e⟩ := hmem f hf
    exact ⟨k, by omega, e⟩

/-- Anthropic ⇒ LTS, dezelfde grootte: een variabele- of constantepoort wordt `x + C 0`. -/
lemma computes_toLts {V F : Type} [Field F] {f : MvPolynomial V F} {s : ℕ}
    (h : Statement.Computes f s) : OMA.S_wpc_vp_vs_vnp.Computes s f := by
  obtain ⟨l, hl, k, hk, rfl⟩ := h
  refine ⟨fun i => l i.val, ?_⟩
  dsimp only
  refine ⟨Or.inr (Or.inr ⟨⟨k, hk⟩, hk, rfl⟩), fun i => ?_⟩
  rcases hl i.val i.isLt with ⟨x, hx⟩ | ⟨c, hc⟩ | ⟨a, ha, b, hb, he⟩ | ⟨a, ha, b, hb, he⟩
  · exact ⟨X x, C 0, Or.inl ⟨x, rfl⟩, Or.inr (Or.inl ⟨0, rfl⟩), Or.inl (by simp [hx])⟩
  · exact ⟨C c, C 0, Or.inr (Or.inl ⟨c, rfl⟩), Or.inr (Or.inl ⟨0, rfl⟩), Or.inl (by simp [hc])⟩
  · exact ⟨l a, l b, Or.inr (Or.inr ⟨⟨a, by omega⟩, ha, rfl⟩),
      Or.inr (Or.inr ⟨⟨b, by omega⟩, hb, rfl⟩), Or.inl he⟩
  · exact ⟨l a, l b, Or.inr (Or.inr ⟨⟨a, by omega⟩, ha, rfl⟩),
      Or.inr (Or.inr ⟨⟨b, by omega⟩, hb, rfl⟩), Or.inr (Or.inr he)⟩

/-- LTS ⇒ Anthropic: `s` poorten worden hooguit `5 * s + 1` plaatsen. -/
lemma computes_ofLts {V F : Type} [Field F] {f : MvPolynomial V F} {s : ℕ}
    (h : OMA.S_wpc_vp_vs_vnp.Computes s f) : ∀ t, 5 * s + 1 ≤ t → Statement.Computes f t := by
  obtain ⟨v, hv⟩ := h
  dsimp only at hv
  obtain ⟨hout, hg⟩ := hv
  have conv : ∀ (L : List (MvPolynomial V F)) (k : ℕ) (x : MvPolynomial V F),
      (∀ j : Fin s, j.val < k → v j ∈ L) →
      ((∃ j : V, X j = x) ∨ (∃ a : F, C a = x) ∨ ∃ j : Fin s, j.val < k ∧ v j = x) →
      (∃ w, x = X w) ∨ (∃ c, x = C c) ∨ x ∈ L := by
    rintro L k x hL (⟨j, rfl⟩ | ⟨a, rfl⟩ | ⟨j, hj, rfl⟩)
    · exact Or.inl ⟨j, rfl⟩
    · exact Or.inr (Or.inl ⟨a, rfl⟩)
    · exact Or.inr (Or.inr (hL j hj))
  have key : ∀ i ≤ s, ∃ L : List (MvPolynomial V F), Valid L ∧ L.length ≤ 5 * i ∧
      ∀ j : Fin s, j.val < i → v j ∈ L := by
    intro i
    induction i with
    | zero => intro _; exact ⟨[], Valid.nil, by simp, fun j hj => absurd hj (Nat.not_lt_zero _)⟩
    | succ i ih =>
      intro hi
      obtain ⟨L, hL, hlen, hmem⟩ := ih (by omega)
      obtain ⟨a, b, ha, hb, hw⟩ := hg ⟨i, by omega⟩
      obtain ⟨L', hL', hlen', hw', hsub⟩ := gate hL (conv L i a hmem ha) (conv L i b hmem hb) hw
      refine ⟨L', hL', by omega, fun j hj => ?_⟩
      rcases Nat.lt_succ_iff_lt_or_eq.mp hj with hj | hj
      · exact hsub _ (hmem j hj)
      · have : j = ⟨i, by omega⟩ := Fin.ext hj
        rw [this]
        exact hw'
  intro t ht
  obtain ⟨L, hL, hlen, hmem⟩ := key s le_rfl
  obtain ⟨L', hL', hlen', hf, -⟩ := ensure hL (conv L s f (fun j _ => hmem j j.isLt) hout)
  exact computes_of_valid hL' hf (by omega)

/-! ## De klassen -/

variable {F : Type} [Field F]

lemma isVP_of_mem (f : Statement.Family.{0} F) (hf : f ∈ Statement.VP F) :
    @OMA.S_wpc_vp_vs_vnp.IsVP F _ f.vars f.fin f.poly := by
  obtain ⟨a, ha⟩ := hf
  exact ⟨⟨pb_of_le fun n => (ha n).1, pb_of_le fun n => (ha n).2.1⟩,
    fun n => n ^ a + a, pb_of_le fun n => le_rfl, fun n => computes_toLts (ha n).2.2⟩

lemma mem_of_isVP (f : Statement.Family.{0} F)
    (hf : @OMA.S_wpc_vp_vs_vnp.IsVP F _ f.vars f.fin f.poly) : f ∈ Statement.VP F := by
  obtain ⟨⟨h1, h2⟩, s, hs, hc⟩ := hf
  obtain ⟨a1, ha1⟩ := le_of_pb' h1
  obtain ⟨a2, ha2⟩ := le_of_pb' h2
  obtain ⟨a3, ha3⟩ := le_of_pb' (pb_affine' hs 5)
  refine ⟨max a1 (max a2 a3), fun n => ⟨ha1 _ (le_max_left _ _) n, ha2 _ ?_ n,
    computes_ofLts (hc n) _ (ha3 _ ?_ n)⟩⟩
  · exact (le_max_left _ _).trans (le_max_right _ _)
  · exact (le_max_right _ _).trans (le_max_right _ _)

lemma isVNP_of_mem (f : Statement.Family.{0} F) (hf : f ∈ Statement.VNP F) :
    @OMA.S_wpc_vp_vs_vnp.IsVNP F _ f.vars f.fin f.poly := by
  obtain ⟨r, g, hg, hsum⟩ := hf
  have hvp := isVP_of_mem _ hg
  obtain ⟨a, ha⟩ := hg
  have hc : ∀ n, Fintype.card (f.vars n) + r n ≤ n ^ a + a := fun n => by
    have h1 : Fintype.card (f.vars n ⊕ Fin (r n)) ≤ n ^ a + a := (ha n).1
    simpa [Fintype.card_sum, Fintype.card_fin] using h1
  have hdeg : ∀ n, (f.poly n).totalDegree ≤ n ^ a + a := fun n => by
    rw [hsum n]
    exact (totalDegree_sum_aeval_le (g n)).trans (ha n).2.1
  refine ⟨⟨pb_of_le (a := a) fun n => by have := hc n; omega, pb_of_le hdeg⟩,
    fun n => Fin (r n), fun n => inferInstance, g, pb_of_le (a := a) fun n => ?_, hvp, fun n => ?_⟩
  · have := hc n
    simp only [Fintype.card_fin]
    omega
  · rw [hsum n]
    refine Finset.sum_congr (Finset.ext fun _ => by simp) fun e _ => ?_
    have hfun : (Sum.elim X fun i => if e i then (1 : MvPolynomial (f.vars n) F) else 0) =
        Sum.elim X fun i => C (if e i then 1 else 0) := by
      funext i
      cases i with
      | inl => rfl
      | inr i => by_cases h : e i <;> simp [h]
    rw [hfun, aeval_def, algebraMap_eq, coe_eval₂Hom]

/-! ## De brug -/

theorem bridge (h : Statement.Separation.{0}) : OMA.S_wpc_vp_vs_vnp.Statement := by
  intro F _
  obtain ⟨f, hvnp, hvp⟩ := Set.exists_of_ssubset (h F)
  exact ⟨f.vars, f.fin, f.poly, isVNP_of_mem f hvnp, fun h' => hvp (mem_of_isVP f h')⟩

end LtsBridge
